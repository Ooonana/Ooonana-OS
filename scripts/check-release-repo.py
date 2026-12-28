#!/usr/bin/env python3
"""Read-only ISO repository gate. Never execute package metadata."""
import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shlex
import stat
import subprocess
import tarfile

ROOT = Path(__file__).resolve().parents[1]
IDENTIFIER = re.compile(r"[A-Za-z0-9_.+-]+")


def metadata(path, raw=None):
    if raw is None:
        raw = path.read_bytes()
    values = {}
    for line in raw.decode("utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        match = re.fullmatch(r"OOONANA_PKG_([A-Z0-9_]+)=(.*)", line)
        if not match or "$" in match[2] or chr(96) in match[2]:
            raise ValueError(f"Nonliteral package metadata: {path.name}")
        tokens = shlex.split(match[2], comments=True)
        if len(tokens) != 1 or match[1] in values:
            raise ValueError(f"Invalid package metadata: {path.name}")
        values[match[1]] = tokens[0]
    if values.get("ID") != path.stem or not IDENTIFIER.fullmatch(path.stem):
        raise ValueError(f"Package ID mismatch: {path.name}")
    if not values.get("VERSION") or not values.get("SUMMARY"):
        raise ValueError(f"Incomplete package metadata: {path.name}")
    return values


def safe_file(repo, relative):
    path = PurePosixPath(relative)
    if path.is_absolute() or ".." in path.parts or "\\" in relative:
        raise ValueError(f"Unsafe repository path: {relative}")
    # Avoid walking every ancestor of the WSL mount twice per manifest entry.
    # Inspect every component below the repository, retaining the full
    # containment check for paths that actually include links.
    target = repo / path
    item = repo
    try:
        for part in path.parts:
            item = item / part
            mode = item.lstat().st_mode
            if stat.S_ISLNK(mode):
                if target.resolve().is_relative_to(repo.resolve()) and target.is_file():
                    return target
                break
        else:
            if path.parts and stat.S_ISREG(mode):
                return target
    except (FileNotFoundError, NotADirectoryError):
        pass
    raise ValueError(f"Repository file missing/outside root: {relative}")


def validate_native_controls(repo, package):
    if "native-controls-v1" not in package.get("COMPONENTS", "").split():
        raise ValueError("i3wm lacks native controls; build/repack verified i3 controls candidate")
    if "native-frame-theme-v1" not in package.get("COMPONENTS", "").split():
        raise ValueError("i3wm lacks color-only frame updates; rebuild native candidate")
    archive = safe_file(repo, package.get("ARCHIVE", ""))
    if hashlib.sha256(archive.read_bytes()).hexdigest() != package.get("SHA256"):
        raise ValueError("i3wm native archive checksum mismatch")
    with tarfile.open(archive) as bundle:
        members = {item.name.removeprefix("./"): item for item in bundle}
        def read(name, limit):
            item = members.get(name)
            if item is None or not item.isfile() or item.size > limit:
                raise ValueError("i3wm native provenance/payload missing or oversized: " + name)
            return bundle.extractfile(item).read(limit + 1)
        binary = read("usr/bin/i3", 16 * 1024 * 1024)
        manifest = json.loads(read("usr/share/doc/i3/ooonana-controls/build-manifest.json", 65536))
    pins = json.loads((ROOT / "packages/i3wm/source-pins.json").read_text())
    if (not isinstance(manifest, dict) or not binary.startswith(b"\x7fELF") or manifest.get("control_api") != 1 or manifest.get("frame_theme_api") != 1
            or manifest.get("source") != pins or manifest.get("binary_sha256") != hashlib.sha256(binary).hexdigest()):
        raise ValueError("i3wm native binary/source provenance differs")
    inputs = manifest.get("inputs")
    for name in ("scripts/patch-i3-controls.py", "packages/i3wm/ooonana_controls.h"):
        if not isinstance(inputs, dict) or inputs.get(name) != hashlib.sha256((ROOT / name).read_bytes()).hexdigest():
            raise ValueError("i3wm native build inputs stale: " + name)


def validate_lock_manifest(manifest, binary):
    pins = json.loads((ROOT / "packages/i3lock/source-pins.json").read_text())
    if (not isinstance(manifest, dict) or not binary.startswith(b"\x7fELF")
            or manifest.get("lock_visual_api") != 1 or manifest.get("source") != pins
            or manifest.get("auth_source_unchanged") is not True
            or manifest.get("compile_network") != "disabled"
            or not re.fullmatch(r"[a-f0-9]{64}", str(manifest.get("auth_source_sha256", "")))
            or manifest.get("binary_sha256") != hashlib.sha256(binary).hexdigest()):
        raise ValueError("i3lock native authentication/source/binary provenance differs")
    for name in ("scripts/patch-i3lock-visuals.py", "packages/i3lock/ooonana_lock_visuals.h",
                 "packages/i3lock/ooonana_lock_interaction.h"):
        inputs = manifest.get("inputs")
        if not isinstance(inputs, dict) or inputs.get(name) != hashlib.sha256((ROOT / name).read_bytes()).hexdigest():
            raise ValueError("i3lock native build inputs stale: " + name)


def validate_native_lock(repo, package):
    if "native-lock-visuals-v1" not in package.get("COMPONENTS", "").split():
        raise ValueError("i3lock lacks verified native lock presentation; rebuild candidate")
    archive = safe_file(repo, package.get("ARCHIVE", ""))
    if hashlib.sha256(archive.read_bytes()).hexdigest() != package.get("SHA256"):
        raise ValueError("i3lock native archive checksum mismatch")
    with tarfile.open(archive) as bundle:
        names = {}
        for item in bundle:
            name = item.name.removeprefix("./")
            if name in names:
                raise ValueError("Duplicate native locker archive entry")
            names[name] = item
        def read(name, limit):
            item = names.get(name)
            if item is None or not item.isfile() or item.size > limit:
                raise ValueError("Native locker provenance/payload missing or oversized")
            return bundle.extractfile(item).read(limit + 1)
        binary = read("usr/bin/i3lock", 8 * 1024 * 1024)
        manifest = json.loads(read("usr/share/doc/i3lock/ooonana-visuals/build-manifest.json", 65536))
    validate_lock_manifest(manifest, binary)


QT_UPSTREAM_SHA = "6fe530e22bcaf2b050c086bfc9f9b62c62d316c9659b0de4ae2e2118ac4980da"
QT_INPUTS = ("scripts/patch-qt-portal.py", "scripts/build-qt-portal-candidate.sh", "packages/qt-portal/CMakeLists.txt")
QT_DOC = "usr/share/doc/qt6/ooonana-portal/"
QT_PLUGIN = "usr/lib/qt6/plugins/platformthemes/libqxdgdesktopportal.so"

# The existing signed Qt archive embeds the pre-SSD build script. The only
# changes to that script are host workspace checks before the chroot starts.
# Bind all three digests. New builds must match the current checkout exactly.
QT_STORAGE_MIGRATION = (
    "a1e5affce54d66bf250b4d2302a37b8d1861ef6159d1133645c2a2ee2685408d",
    "2f94e400f4bfc6a305971f8c0c27a7a5c4d9be28f97cdd8a7b75446bc708585e",
    "cd0f97c5c5753d00bed28a72a92134aa6270f769e5ad75ccec2a2ec14186d327",
)


def validate_qt_manifest(manifest, binary, *, archive_sha256=None):
    pins = json.loads((ROOT / "packages/qt-portal/source-pins.json").read_text())
    if (not isinstance(manifest, dict) or len(binary) < 20 or binary[:6] != b"\x7fELF\x02\x01"
            or int.from_bytes(binary[16:18], "little") != 3 or int.from_bytes(binary[18:20], "little") != 62
            or manifest.get("component") != "qt-portal-live-palette-v1" or manifest.get("source") != pins
            or manifest.get("compile_network") != "disabled"
            or manifest.get("binary_sha256") != hashlib.sha256(binary).hexdigest()):
        raise ValueError("Native Qt source/ABI/binary provenance differs")
    inputs = manifest.get("inputs")
    for name in QT_INPUTS:
        recorded = inputs.get(name) if isinstance(inputs, dict) else None
        current = hashlib.sha256((ROOT / name).read_bytes()).hexdigest()
        if (name == "scripts/build-qt-portal-candidate.sh" and
                (archive_sha256, recorded, current) == QT_STORAGE_MIGRATION):
            continue
        if recorded != current:
            raise ValueError("Native Qt build inputs stale: " + name)


def validate_native_qt(repo, package):
    if "native-portal-palette-v1" not in package.get("COMPONENTS", "").split():
        raise ValueError("Qt X11 package lacks verified live portal palette; repack candidate")
    archive = safe_file(repo, package.get("ARCHIVE", ""))
    if hashlib.sha256(archive.read_bytes()).hexdigest() != package.get("SHA256"):
        raise ValueError("Native Qt archive checksum mismatch")
    with tarfile.open(archive) as bundle:
        members = {}
        for item in bundle:
            name = item.name.removeprefix("./")
            if PurePosixPath(name).is_absolute() or ".." in PurePosixPath(name).parts or name in members:
                raise ValueError("Unsafe/duplicate native Qt archive entry")
            members[name] = item
        def read(name, limit=65536):
            item = members.get(name)
            if item is None or not item.isfile() or item.size > limit:
                raise ValueError("Native Qt provenance/payload missing or oversized: " + name)
            return bundle.extractfile(item).read(limit + 1)
        binary = read(QT_PLUGIN, 8 * 1024 * 1024)
        manifest = json.loads(read(QT_DOC + "build-manifest.json"))
        validate_qt_manifest(manifest, binary, archive_sha256=package["SHA256"])
        provenance = json.loads(read(QT_DOC + "package-provenance.json"))
        if provenance.get("upstream_sha256") != QT_UPSTREAM_SHA or provenance.get("packager_sha256") != hashlib.sha256((ROOT / "scripts/build-qt-portal-package.py").read_bytes()).hexdigest():
            raise ValueError("Native Qt package provenance differs")
        pins = json.loads(read(QT_DOC + "source-pins.json"))
        if pins != manifest["source"]: raise ValueError("Native Qt bundled source pins differ")
        for name in QT_INPUTS:
            if hashlib.sha256(read(QT_DOC + name)).hexdigest() != manifest["inputs"][name]:
                raise ValueError("Native Qt bundled build input differs: " + name)
        for name, digest in pins["files"].items():
            if hashlib.sha256(read(QT_DOC + "vendor/" + name, 256 * 1024)).hexdigest() != digest:
                raise ValueError("Native Qt bundled vendor source differs: " + name)


def validate(repo, profile, key=None, expected_core=None, require_native_controls=False,
             without_chromium=False):
    if (repo / "CURRENT").is_file():
        generation = (repo / "CURRENT").read_text().strip()
        if not re.fullmatch(r"[0-9a-f]{64}", generation):
            raise ValueError("Invalid generation pointer")
        repo = repo / "generations" / generation
    # Verify exactly the bytes we parse. Each extra open on a WSL host mount
    # adds a round trip and can observe a different version of the file.
    checksums = (repo / "SHA256SUMS").read_bytes()
    signature = repo / "SHA256SUMS.sig"
    if key is not None and not signature.is_file():
        raise ValueError("Trusted-key validation requires signed manifest")
    if signature.is_file():
        if key is None or not key.is_file():
            raise ValueError("Signed repository needs explicit trusted public key")
        subprocess.run([os.environ.get("OOONANA_OPENSSL", "openssl"), "dgst", "-sha256",
                        "-verify", str(key), "-signature", str(signature)],
                       input=checksums, check=True, stdout=subprocess.DEVNULL)
    sums = {}
    for line in checksums.decode("utf-8").splitlines():
        digest, relative = line.split("  ", 1)
        if not re.fullmatch(r"[0-9a-f]{64}", digest) or relative in sums:
            raise ValueError("Invalid checksum manifest")
        safe_file(repo, relative)
        sums[relative] = digest
    packages = {}
    for path in repo.glob("*.pkg"):
        raw = path.read_bytes()
        if hashlib.sha256(raw).hexdigest() != sums.get(path.name):
            raise ValueError(f"Stale index/checksum entry: {path.stem}")
        packages[path.stem] = metadata(path, raw)
    bases = {p.get("BASE") for p in packages.values() if p.get("KIND") == "apk" and p.get("BASE")}
    if len(bases) > 1:
        raise ValueError("Mixed userland branches cannot be released")
    manifest = repo / "BUILD-MANIFEST.json"
    if manifest.is_file():
        raw_manifest = manifest.read_bytes()
        if sums.get(manifest.name) != hashlib.sha256(raw_manifest).hexdigest():
            raise ValueError("Build manifest checksum mismatch")
        declared = json.loads(raw_manifest).get("userland_base")
        if bases and declared not in (None, "unverified", next(iter(bases))):
            raise ValueError("Userland provenance differs from build manifest")
    if expected_core and expected_core.startswith("0.10."):
        if any(p.get("KIND") == "apk" and p.get("BASE") != "alpine-v3.24" for p in packages.values()):
            raise ValueError("Core 0.10 requires coherent supported alpine-v3.24 packages")
    index = {}
    raw_index = (repo / "index.tsv").read_bytes()
    for line in raw_index.decode("utf-8").splitlines():
        fields = line.split("\t")
        if len(fields) != 7 or fields[0] in index:
            raise ValueError("Invalid/duplicate package index row")
        index[fields[0]] = fields
    if set(index) != set(packages):
        raise ValueError("Package index/metadata inventory differs")
    for name, values in packages.items():
        row = index[name]
        digest = sums[f"{name}.pkg"]
        wanted = [name, values["VERSION"], values.get("KIND", "bundle"), values["SUMMARY"],
                  values.get("DEPS") or "-", values.get("ARCHIVE") or "-", digest]
        if row != wanted:
            raise ValueError(f"Stale index/checksum entry: {name}")
        archive = values.get("ARCHIVE")
        if archive:
            safe_file(repo, archive)
            if not values.get("SHA256") or sums.get(archive) != values["SHA256"]:
                raise ValueError(f"Archive checksum metadata differs: {name}")
    index_digest = hashlib.sha256(raw_index).hexdigest()
    if sums.get("index.tsv") != index_digest:
        raise ValueError("Index checksum mismatch")
    required = [line.split("#", 1)[0].strip() for line in profile.read_text().splitlines()]
    required = [name for name in required if name]
    for name in ("base", "branding", "i3", "full-i3", "ooonana-core", "ooonana-core-runtime", "openvino-chat"):
        if name not in packages:
            raise ValueError(f"Full-i3 repository missing: {name}")
    bundled = set(packages["i3"].get("DEPS", "").split())
    for name in required:
        if name not in packages:
            raise ValueError(f"Profile package missing: {name}")
        if name not in {"base", "branding", "i3", "full-i3"} and name not in bundled:
            raise ValueError(f"stale i3.pkg dependency bundle: {name}; refresh metadata-only staging")
    if expected_core and packages["ooonana-core-runtime"]["VERSION"] != expected_core:
        raise ValueError("Cached core version differs from source")
    visited = set()
    def closure(name):
        if name in visited:
            return
        if name not in packages:
            raise ValueError(f"Dependency closure missing: {name}")
        visited.add(name)
        for dependency in packages[name].get("DEPS", "").split():
            if not IDENTIFIER.fullmatch(dependency):
                raise ValueError(f"Invalid dependency: {name}")
            closure(dependency)
    targets = ["full-i3"]
    omitted = set()
    if without_chromium:
        browser = {"chromium", "chromium-common"}
        omitted = browser | {"i3", "full-i3"}
        # Expand only the two metadata-only wrappers. Leave signed package
        # records intact and let the package manager install normal dependencies.
        for name in ("full-i3", "i3"):
            if (packages[name].get("ARCHIVE") or packages[name].get("CONFLICTS")
                    or any((repo / "hooks").glob(f"{name}.*"))):
                raise ValueError(f"Slim ISO requires a metadata-only wrapper: {name}")
        targets = []
        for name in packages["full-i3"].get("DEPS", "").split():
            if name == "i3":
                targets.extend(dep for dep in packages["i3"].get("DEPS", "").split() if dep not in browser)
            elif name not in browser:
                targets.append(name)
        targets = list(dict.fromkeys(targets))

    for name in targets:
        closure(name)
    for name in ("base", "branding", "i3", *required):
        if name in omitted:
            continue
        if name not in visited:
            raise ValueError(f"Full-i3 install closure missing: {name}")
    for target in ("ooonana-core", "openvino-chat"):
        closure(target)
    if visited & omitted:
        raise ValueError("Slim ISO has required dependencies on omitted packages: " +
                         ", ".join(sorted(visited & omitted)))
    if require_native_controls:
        validate_native_controls(repo, packages.get("i3wm", {}))
        validate_native_lock(repo, packages.get("i3lock", {}))
        if "qt6-qtbase-x11" in packages:
            validate_native_qt(repo, packages["qt6-qtbase-x11"])
    return repo, len(packages), len(visited), targets


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", required=True, type=Path)
    parser.add_argument("--profile", type=Path, default=ROOT / "configs/packages/full-i3.list")
    parser.add_argument("--public-key", type=Path)
    parser.add_argument("--core-version")
    parser.add_argument("--require-native-controls", action="store_true")
    parser.add_argument("--without-chromium", action="store_true")
    parser.add_argument("--print-install-targets", action="store_true")
    args = parser.parse_args()
    try:
        repo, count, closure_count, targets = validate(
            args.repo, args.profile, args.public_key, args.core_version,
            args.require_native_controls, args.without_chromium)
    except (OSError, ValueError, tarfile.TarError, subprocess.CalledProcessError) as error:
        parser.exit(1, f"FAIL: release repository: {error}\n")
    if args.print_install_targets:
        print("\n".join(targets))
    else:
        print(f"OOONANA_RELEASE_REPO_OK {count} packages; {closure_count} dependency nodes; {repo}")
