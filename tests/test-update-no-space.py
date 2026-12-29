#!/usr/bin/env python3
"""Exercise the real package CLI on a private 8 MiB tmpfs. No block devices."""
import hashlib
import io
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tarfile
import tempfile


CLI = Path(__file__).resolve().parents[1] / "packages/ooonana/usr/bin/ooonana"
CAP = 8 * 1024**2


def exercise(volume, work):
    # Never run the full-volume write outside the bounded, newly mounted tmpfs.
    if (not volume.is_mount() or volume.stat().st_dev == work.stat().st_dev
            or shutil.disk_usage(volume).total != CAP or any(volume.iterdir())):
        raise RuntimeError("Expected a new, empty 8 MiB filesystem")
    repo = work / "repo"
    repo.mkdir()
    root, state = volume / "root", volume / "state"
    env = dict(os.environ, LC_ALL="C", OOONANA_ROOT=str(root), OOONANA_STATE_DIR=str(state),
               OOONANA_CACHE_DIR=str(work / "cache"), OOONANA_REPO_DIR=str(repo),
               OOONANA_SOURCES_DIR=str(work / "sources"))

    def run(*args, success=True):
        result = subprocess.run(["sh", str(CLI), *args], env=env, stdin=subprocess.DEVNULL,
                                text=True, capture_output=True, timeout=60)
        output = result.stdout + result.stderr
        assert (result.returncode == 0) == success, output
        return output

    def package(version, extra=0):
        archive = repo / "sample.tar.gz"
        with tarfile.open(archive, "w:gz") as stream:
            for name, data in [("etc/sample.conf", b"default=" + version),
                               ("usr/share/sample/data", version),
                               ("usr/share/sample/large", bytes(extra))]:
                entry = tarfile.TarInfo(name)
                entry.size = len(data)
                stream.addfile(entry, io.BytesIO(data))
        fields = dict(ID="sample", VERSION=version.decode(), KIND="archive", SUMMARY="Full disk",
                      DEPS="", ARCHIVE=archive.name, SHA256=hashlib.sha256(archive.read_bytes()).hexdigest())
        (repo / "sample.pkg").write_text("".join(f'OOONANA_PKG_{k}="{v}"\n' for k, v in fields.items()))
        run("repo", "index", str(repo))

    package(b"1")
    run("get", "sample")
    config = root / "etc/sample.conf"
    config.write_bytes(b"local override")
    config.chmod(0o640)
    record = state / "installed/sample.pkg"
    original = record.read_bytes()
    package(b"2", CAP + 4096)
    output = run("upgrade", "sample", success=False)
    assert "No space left on device" in output or "Wrote only" in output, output
    assert "restored previous package" in output, output
    assert not list(state.glob(".replace-*")) and not list(state.glob(".preparing-*"))
    assert record.read_bytes() == original
    assert (root / "usr/share/sample/data").read_bytes() == b"1"
    assert (root / "usr/share/sample/large").stat().st_size == 0
    assert config.read_bytes() == b"local override" and config.stat().st_mode & 0o777 == 0o640
    package(b"2")
    run("upgrade", "sample")
    assert (root / "usr/share/sample/data").read_bytes() == b"2"
    assert config.read_bytes() == b"local override"
    print("ok update-no-space: real ENOSPC, rollback, config and successful retry")


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "--mounted":
        work = Path(sys.argv[2])
        exercise(work / "volume", work)
        sys.exit(0)
    with tempfile.TemporaryDirectory(prefix="ooonana-enospc-") as temp:
        work = Path(temp)
        volume = work / "volume"
        volume.mkdir()
        # The kernel discards the mount when this child exits, including on failure.
        subprocess.run(["unshare", "--user", "--map-root-user", "--mount", "--propagation",
                        "private", "sh", "-ec",
                        'mount -t tmpfs -o size=8M,nosuid,nodev,mode=0700 tmpfs "$1/volume"; '
                        'exec "$2" -B "$3" --mounted "$1"',
                        "fixture", str(work), sys.executable, str(Path(__file__).resolve())],
                       check=True, timeout=180)
