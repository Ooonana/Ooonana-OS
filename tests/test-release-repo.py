#!/usr/bin/env python3
"""Regression gate: stale bundles, missing closure, tampered metadata/index."""
from collections import Counter
import importlib.util
import json
from pathlib import Path
import subprocess
import sys
import tempfile
from unittest.mock import patch

root = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("gate", root / "scripts/check-release-repo.py")
gate = importlib.util.module_from_spec(spec)
spec.loader.exec_module(gate)
with tempfile.TemporaryDirectory() as temporary:
    repo = Path(temporary) / "repo"
    repo.mkdir()
    profile = Path(temporary) / "profile"
    profile.write_text("openssl\n")
    (repo / "escape").symlink_to(profile)
    (repo / "escape-dir").symlink_to(profile.parent, target_is_directory=True)
    for name in ("escape", "escape-dir/profile", "../profile", str(profile), "missing", "."):
        try:
            gate.safe_file(repo, name)
        except ValueError:
            pass
        else:
            raise AssertionError(f"Accepted invalid repository path {name}")
    (repo / "escape-dir").unlink()
    (repo / "escape").unlink()
    def package(name, deps="", version="1.0", kind="bundle", base=""):
        (repo / f"{name}.pkg").write_text(
            f'OOONANA_PKG_ID="{name}"\nOOONANA_PKG_VERSION="{version}"\n'
            f'OOONANA_PKG_KIND="{kind}"\nOOONANA_PKG_SUMMARY="Fixture"\nOOONANA_PKG_DEPS="{deps}"\n'
            + (f'OOONANA_PKG_BASE="{base}"\n' if base else ""))
    for name in ("base", "branding", "openssl", "openvino-chat"):
        package(name)
    package("i3", "openssl")
    package("full-i3", "base branding i3 openvino-chat")
    package("ooonana-core", "ooonana-core-runtime")
    package("ooonana-core-runtime", "openssl", "0.9.8")
    def index():
        subprocess.run([sys.executable, str(root / "scripts/index-repo-fast.py"), "--repo", str(repo)], check=True, capture_output=True)
    def reject(needle, key=None, core="0.9.8", without_chromium=False):
        try:
            gate.validate(repo, profile, key=key, expected_core=core, without_chromium=without_chromium)
        except ValueError as error:
            assert needle in str(error), str(error)
        else:
            raise AssertionError("Invalid repository accepted")
    index()
    assert gate.validate(repo, profile, expected_core="0.9.8")[1] == 8
    reject("Trusted-key validation requires signed manifest",
           key=root / "packages/ooonana/etc/ooonana/trusted-keys/repository-20261002.pub")
    package("full-i3", "base branding")
    index()
    reject("Full-i3 install closure missing: i3")
    package("full-i3", "base i3 openvino-chat")
    index()
    reject("Full-i3 install closure missing: branding")
    package("full-i3", "base branding i3 openvino-chat")
    index()
    package("i3")
    index()
    reject("stale i3.pkg dependency bundle: openssl")
    package("i3", "openssl")
    package("openvino-chat", "missing-runtime")
    index()
    reject("Dependency closure missing: missing-runtime")
    package("openvino-chat")
    index()
    package("openssl", version="tampered")
    reject("Stale index/checksum entry")
    package("openssl")
    index()
    (repo / "index.tsv").write_text((repo / "index.tsv").read_text() + "\n")
    reject("Invalid/duplicate package index row")
    (repo / "CURRENT").write_text("../escape\n")
    reject("Invalid generation pointer")
    (repo / "CURRENT").unlink()
    package("openssl", kind="apk", base="alpine-v3.24")
    package("openvino-chat", kind="apk", base="alpine-v3.20")
    index()
    reject("Mixed userland")
    package("openvino-chat")
    package("ooonana-core-runtime", "openssl", "0.10.0")
    package("ooonana-core", "ooonana-core-runtime", "0.10.0")
    manifest = repo / "BUILD-MANIFEST.json"
    manifest.write_text(json.dumps({"userland_base": "alpine-v3.24"}, indent=2))
    index()
    opens = Counter()
    original_open = Path.open

    def count_open(path, *args, **kwargs):
        opens[path] += 1
        return original_open(path, *args, **kwargs)

    with patch.object(Path, "open", count_open):
        gate.validate(repo, profile, expected_core="0.10.0")
    for path in [*repo.glob("*.pkg"), manifest, repo / "SHA256SUMS", repo / "index.tsv"]:
        assert opens[path] == 1, (path.name, opens[path])
    manifest.write_text(json.dumps({"userland_base": "alpine-v3.20"}, indent=2))
    reject("Build manifest checksum mismatch", core="0.10.0")
    index()
    reject("Userland provenance differs", core="0.10.0")
    manifest.write_text(json.dumps({"userland_base": "alpine-v3.24"}, indent=2))
    package("openssl", kind="apk")
    index()
    reject("coherent supported", core="0.10.0")
    package("openssl", kind="apk", base="alpine-v3.24")
    profile.write_text("openssl\nrofi\nrofi-x11-wayland\n")
    package("rofi")
    package("i3", "openssl rofi")
    index()
    reject("Profile package missing: rofi-x11-wayland", core="0.10.0")
    package("rofi-x11-wayland", "rofi")
    index()
    reject("stale i3.pkg dependency bundle: rofi-x11-wayland", core="0.10.0")
    package("i3", "openssl rofi rofi-x11-wayland")
    index()
    gate.validate(repo, profile, expected_core="0.10.0")
    package("chromium", "chromium-common")
    package("chromium-common")
    package("i3", "openssl rofi rofi-x11-wayland chromium")
    profile.write_text(profile.read_text() + "chromium\n")
    index()
    _, _, normal_count, normal = gate.validate(repo, profile)
    _, _, slim_count, slim = gate.validate(repo, profile, without_chromium=True)
    assert normal == ["full-i3"] and normal_count - slim_count == 4
    assert slim == ["base", "branding", "openssl", "rofi", "rofi-x11-wayland", "openvino-chat"]
    package("rofi", "chromium")
    index()
    reject("required dependencies on omitted packages: chromium", core="0.10.0", without_chromium=True)
    (repo / "hooks").mkdir()
    (repo / "hooks/i3.install").touch()
    index()
    reject("metadata-only wrapper: i3", core="0.10.0", without_chromium=True)
print("ok release-repo: bundle/install closure, metadata/index, generation/signature guards")
