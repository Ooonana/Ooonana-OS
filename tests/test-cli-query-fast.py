#!/usr/bin/env python3
"""Indexed queries and upgrades retain checksum, signature and source behavior."""
import hashlib
from http.server import BaseHTTPRequestHandler, HTTPServer
import importlib.util
import os
from pathlib import Path
import shutil
import socket
import subprocess
import tarfile
import tempfile
import threading

root = Path(__file__).resolve().parents[1]
cli = root / "packages/ooonana/usr/bin/ooonana"
spec = importlib.util.spec_from_file_location("indexer", root / "scripts/index-repo-fast.py")
indexer = importlib.util.module_from_spec(spec)
spec.loader.exec_module(indexer)

with tempfile.TemporaryDirectory(prefix="ooonana-query-") as temporary:
    work = Path(temporary)
    repo, state, sources, cache = (work / name for name in ("repo", "state", "sources", "cache"))
    for directory in (repo, state / "installed", sources, cache):
        directory.mkdir(parents=True)
    for ident, version in (("alpha", "1.2"), ("beta", "2.0")):
        (repo / f"{ident}.pkg").write_text(
            f'OOONANA_PKG_ID="{ident}"\nOOONANA_PKG_VERSION="{version}"\n'
            f'OOONANA_PKG_SUMMARY="{ident} fixture"\nOOONANA_PKG_KIND="bundle"\n'
        )
    (state / "installed/alpha.pkg").write_bytes((repo / "alpha.pkg").read_bytes())
    env = dict(os.environ, OOONANA_ROOT=str(work / "target"), OOONANA_REPO_DIR=str(repo),
               OOONANA_STATE_DIR=str(state), OOONANA_SOURCES_DIR=str(sources),
               OOONANA_CACHE_DIR=str(cache), TMPDIR=str(work))

    def query(*args, error=None):
        result = subprocess.run(["sh", str(cli), *args], env=env, capture_output=True, text=True)
        if error:
            assert result.returncode != 0 and error in result.stderr, result
        else:
            assert result.returncode == 0, result.stderr
        return result.stdout

    indexer.index(repo)
    cold = query("list")
    assert [line.split(None, 3) for line in cold.splitlines()] == [
        ["alpha", "1.2", "installed", "alpha fixture"],
        ["beta", "2.0", "available", "beta fixture"],
    ], repr(cold)
    assert not (cache / "index.tsv").exists(), "Read-only list warmed shared index"
    assert not list(work.glob("ooonana-checksums.*")), "Per-query cache leaked"

    original = (repo / "beta.pkg").read_bytes()
    (repo / "beta.pkg").write_bytes(original + b"# tampered\n")
    query("list", error="metadata checksum mismatch")
    (repo / "beta.pkg").write_bytes(original)
    original_sums = (repo / "SHA256SUMS").read_bytes()
    (repo / "SHA256SUMS").write_bytes(original_sums.replace(b"\n", b"\r\n"))
    assert query("list") == cold, "CRLF checksum manifest unsupported"
    (repo / "SHA256SUMS").write_bytes(b"")
    query("list", error="missing checksum: alpha.pkg")
    (repo / "SHA256SUMS").unlink()
    assert query("list") == cold, "Legacy unsigned metadata unsupported"
    (repo / "SHA256SUMS").write_bytes(original_sums)
    original_index = (repo / "index.tsv").read_bytes()
    (repo / "index.tsv").write_bytes(original_index + b"# tampered\n")
    query("list", error="metadata checksum mismatch")
    (repo / "index.tsv").write_bytes(original_index.replace(b"beta\t2.0", b"beta\t9.0"))
    sums = (repo / "SHA256SUMS").read_text().splitlines()
    digest = hashlib.sha256((repo / "index.tsv").read_bytes()).hexdigest()
    (repo / "SHA256SUMS").write_text("\n".join(
        f"{digest}  index.tsv" if line.endswith("  index.tsv") else line for line in sums
    ) + "\n")
    query("list", error="repo index version mismatch: beta")

    key, public = work / "fixture.pem", work / "fixture.pub"
    subprocess.run(["openssl", "genpkey", "-algorithm", "RSA", "-pkeyopt", "rsa_keygen_bits:2048",
                    "-out", str(key)], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    indexer.index(repo, key)
    public.write_bytes((repo / "repo.pub").read_bytes())
    env["OOONANA_BUILTIN_REPO_KEY"] = str(public)
    env["OOONANA_REQUIRE_SIGNED_REPOS"] = "1"
    assert query("list") == cold
    env.pop("OOONANA_BUILTIN_REPO_KEY")
    env["OOONANA_TRUST_REPO_EMBEDDED_KEY"] = "1"
    assert query("list") == cold, "Explicit embedded-key trust lost"
    env.pop("OOONANA_TRUST_REPO_EMBEDDED_KEY")
    env["OOONANA_BUILTIN_REPO_KEY"] = str(public)
    (repo / "SHA256SUMS.sig").write_bytes(b"broken signature")
    query("list", error="repo signature mismatch")
    indexer.index(repo, key)

    # External sources still use normal highest-version selection.
    other = work / "other"
    other.mkdir()
    (other / "beta.pkg").write_text((repo / "beta.pkg").read_text().replace('"2.0"', '"3.0"'))
    indexer.index(other, key)
    (sources / "extra.repo").write_text(
        f'OOONANA_REPO_NAME="extra"\nOOONANA_REPO_URI="{other}"\nOOONANA_REPO_KEY="{public}"\n'
    )
    assert "3.0" in query("list")
    query("update")
    assert "3.0" in query("list")
    assert not list(work.glob("ooonana-checksums.*"))

    # A warm signed generation needs only CURRENT. A corrupted cache or a
    # different generation must go back through the full verification path.
    requests = []
    def generation():
        return hashlib.sha256(b"".join((other / name).read_bytes() for name in
                                      ("SHA256SUMS", "index.tsv", "SHA256SUMS.sig", "repo.pub"))).hexdigest()

    class Mirror(BaseHTTPRequestHandler):
        def log_message(self, *args):
            pass

        def do_GET(self):
            requests.append(self.path)
            pointer = generation()
            if self.path == "/CURRENT":
                data = (pointer + "\n").encode()
            elif self.path.startswith("/generations/" + pointer + "/"):
                name = self.path.rsplit("/", 1)[-1]
                if name not in ("index.tsv", "SHA256SUMS", "SHA256SUMS.sig", "beta.pkg"):
                    self.send_error(404)
                    return
                data = (other / name).read_bytes()
            else:
                self.send_error(404)
                return
            self.send_response(200)
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

    with HTTPServer(("127.0.0.1", 0), Mirror) as server:
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        remote = sources / "mirror.repo"
        remote.write_text(f'OOONANA_REPO_NAME="mirror"\nOOONANA_REPO_URI="http://127.0.0.1:{server.server_port}"\n'
                          f'OOONANA_REPO_KEY="{public}"\n')
        base = cache / "repos/mirror"
        def active():
            return base / "generations" / (base / "CURRENT").read_text().strip()
        try:
            query("update")
            assert (active() / "SHA256SUMS.sig").is_file()
            requests.clear()
            query("update")
            assert requests == ["/CURRENT"], requests
            (active() / "index.tsv").write_text("damaged")
            requests.clear()
            query("update")
            assert any(path.endswith("/index.tsv") for path in requests), requests
            assert (active() / "index.tsv").read_bytes() == (other / "index.tsv").read_bytes()
            repaired = active()
            requests.clear()
            query("update")
            assert active() == repaired and requests == ["/CURRENT"], requests
            original = (other / "beta.pkg").read_bytes()
            (other / "beta.pkg").write_bytes(original.replace(b"3.0", b"3.1"))
            indexer.index(other, key)
            query("update")
            assert b"3.1" in (active() / "index.tsv").read_bytes()
            (other / "beta.pkg").write_bytes(original)
            indexer.index(other, key)
        finally:
            server.shutdown()
            thread.join(timeout=5)
            remote.unlink()
    query("update")

    # The merged display cache stays stale until update. Upgrade must use the
    # current indexes and skip per-package lookups for unchanged packages.
    warmed = (cache / "index.tsv").read_bytes()
    broken = sources / "missing-key.repo"
    broken.write_text(f'OOONANA_REPO_URI="{other}"\nOOONANA_REPO_KEY="{work}/missing.pub"\n')
    for command in (("sources",), ("update",), ("update-status",), ("upgrade", "--dry-run")):
        output = query(*command, error="repo key missing")
        assert "no upgrades" not in output and "No newer versions" not in output
    assert (cache / "index.tsv").read_bytes() == warmed
    broken.unlink()
    installed = state / "installed"
    for number in range(96):
        name = f"current-{number}"
        text = (installed / "alpha.pkg").read_text().replace("alpha", name)
        (repo / f"{name}.pkg").write_text(text)
        (installed / f"{name}.pkg").write_text(text)
        # An older mirror must not trigger full lookups for current packages.
        if number < 3:
            (other / f"{name}.pkg").write_text(text.replace('"1.2"', '"1.1"'))
    indexer.index(other, key)
    archive = repo / "alpha.tar.gz"
    payload = work / "payload"
    payload.write_text("updated\n")
    with tarfile.open(archive, "w:gz") as tar:
        tar.add(payload, arcname="usr/share/alpha/payload")
    (repo / "alpha.pkg").write_text((installed / "alpha.pkg").read_text().replace('"1.2"', '"1.3"') +
        f'OOONANA_PKG_ARCHIVE="{archive.name}"\nOOONANA_PKG_SHA256="{indexer.checksum(archive)}"\n')
    indexer.index(repo, key)
    helpers = work / "lookup-trace"
    helpers.mkdir()
    helpers.joinpath("awk").write_text('''#!/bin/sh
if [ "${1:-}" = -v ]; then
    case "${2:-}" in id=*) printf '%s\n' "$2" >>"$LOOKUPS" ;; esac
fi
exec "$REAL_AWK" "$@"
''')
    helpers.joinpath("awk").chmod(0o755)
    lookups = work / "lookup.log"
    lookups.touch()
    path = env["PATH"]
    env.update(PATH=f"{helpers}:{path}", REAL_AWK=shutil.which("awk"), LOOKUPS=str(lookups))
    assert "alpha 1.2 -> 1.3 [minor]" in query("update-status")
    assert "would upgrade alpha 1.2 -> 1.3" in query("upgrade", "--dry-run")
    assert not any(line.startswith("id=current-") for line in lookups.read_text().splitlines())
    assert (cache / "index.tsv").read_bytes() == warmed
    # A later source can still win after an older offer. Two newer offers
    # must produce one candidate and retain normal repository selection.
    earlier = work / "earlier"
    earlier.mkdir()
    (earlier / "alpha.pkg").write_text((installed / "alpha.pkg").read_text().replace('"1.2"', '"1.1"'))
    indexer.index(earlier, key)
    first = sources / "aaa.repo"
    first.write_text(f'OOONANA_REPO_NAME="early"\nOOONANA_REPO_URI="{earlier}"\nOOONANA_REPO_KEY="{public}"\n')
    (other / "alpha.pkg").write_text((installed / "alpha.pkg").read_text().replace('"1.2"', '"1.4"'))
    indexer.index(other, key)
    update = query("update")
    assert update.count("alpha 1.2 ->") == 1 and "alpha 1.2 -> 1.4" in update, update
    assert "alpha 1.2 -> 1.4 [minor]" in query("update-status")
    assert "would upgrade alpha 1.2 -> 1.4" in query("upgrade", "--dry-run")
    assert not any(line.startswith("id=current-") for line in lookups.read_text().splitlines())
    first.unlink()
    (other / "alpha.pkg").unlink()
    indexer.index(other, key)
    env["PATH"] = path

    index = repo / "index.tsv"
    signed_index = index.read_bytes()
    index.write_bytes(signed_index.replace(b"alpha\t1.3", b"alpha\t1.2"))
    query("update-status", error="sha256 mismatch: index.tsv")
    query("upgrade", "--dry-run", error="sha256 mismatch: index.tsv")
    index.write_bytes(signed_index)
    updated_metadata = (repo / "alpha.pkg").read_bytes()
    (repo / "alpha.pkg").write_bytes(updated_metadata + b"# damaged\n")
    query("upgrade", "-y", error="sha256 mismatch: alpha.pkg")
    (repo / "alpha.pkg").write_bytes(updated_metadata)
    archive_bytes = archive.read_bytes()
    archive.write_bytes(archive_bytes + b"damaged")
    query("upgrade", "-y", error="sha256 mismatch: alpha.tar.gz")
    assert 'VERSION="1.2"' in (installed / "alpha.pkg").read_text()
    assert not (work / "target/usr/share/alpha/payload").exists()
    archive.write_bytes(archive_bytes)
    # An unavailable optional source must not block verified updates from
    # either the builtin repo or another configured source.
    (installed / "beta.pkg").write_bytes((repo / "beta.pkg").read_bytes())
    offline_source = sources / "00-offline.repo"
    with socket.socket() as offline:
        offline.bind(("127.0.0.1", 0))
        address = f"http://127.0.0.1:{offline.getsockname()[1]}"
        offline_source.write_text(f'OOONANA_REPO_NAME="offline"\nOOONANA_REPO_URI="{address}"\n')
        offline_env = dict(env, OOONANA_DOWNLOAD_RETRIES="0",
                           OOONANA_DOWNLOAD_CONNECT_TIMEOUT="1", OOONANA_DOWNLOAD_MAX_TIME="2")
        for args in (["update"], ["update-status"], ["upgrade", "-y"]):
            result = subprocess.run(["sh", str(cli), *args], env=offline_env,
                                    capture_output=True, text=True, timeout=30)
            assert result.returncode == 0 and "source unavailable: offline" in result.stderr, result
            assert result.stderr.count(f"download failed: {address}/index.tsv") == 1, result.stderr
            if args == ["update"]:
                assert "Refresh incomplete (0 cached, 1 skipped)." in result.stdout
        assert "upgraded alpha 1.2 -> 1.3" in result.stdout
        assert "upgraded beta 2.0 -> 3.0" in result.stdout
        current = subprocess.run(["sh", str(cli), "update"], env=offline_env,
                                 capture_output=True, text=True, timeout=30, check=True)
        assert "No newer versions found in available metadata." in current.stdout
        assert "No newer versions found for installed packages." not in current.stdout
    offline_source.unlink()
    assert (work / "target/usr/share/alpha/payload").read_bytes() == payload.read_bytes()
    assert "no upgrades" in query("upgrade", "--dry-run")

    # Older directories may have valid package files outside their index.
    env.pop("OOONANA_REQUIRE_SIGNED_REPOS")
    legacy = work / "legacy repo"
    legacy.mkdir()
    (sources / "legacy.repo").write_text(f'OOONANA_REPO_URI="{legacy}"\n')
    (legacy / "alpha.pkg").write_text((installed / "alpha.pkg").read_text().split("OOONANA_PKG_ARCHIVE=")[0]
                                     .replace('"1.3"', '"1.4"'))
    (legacy / "index.tsv").write_text("beta\t1.0\tbundle\tLegacy beta\n")
    assert "alpha 1.3 -> 1.4 [minor]" in query("update-status")
    assert "would upgrade alpha 1.3 -> 1.4" in query("upgrade", "--dry-run")
    assert not list(work.glob("ooonana-checksums.*"))

    # A predictable pre-created PID symlink must neither receive metadata nor
    # be removed by cleanup. This wrapper execs the CLI with the same PID.
    victim = work / "unrelated"
    victim.mkdir(mode=0o755)
    victim.joinpath("keep").write_text("user data")
    attack = work / "pid-symlink"
    result = subprocess.run(["sh", "-c", '''
printf '%s\\n' "${TMPDIR}/ooonana-checksums.$$" >"$2"
ln -s "$3" "${TMPDIR}/ooonana-checksums.$$"
exec sh "$1" list
''', "sh", str(cli), str(attack), str(victim)], env=env, capture_output=True, text=True)
    assert result.returncode == 0, result.stderr
    assert [entry.name for entry in victim.iterdir()] == ["keep"], "Query followed pre-existing cache symlink"
    assert victim.stat().st_mode & 0o777 == 0o755
    assert victim.joinpath("keep").read_text() == "user data"
    assert Path(attack.read_text().strip()).is_symlink(), "Cleanup removed unrelated pre-existing entry"
    failed = subprocess.run(["sh", str(cli), "list"], env=dict(env, TMPDIR=str(work / "absent")),
                            capture_output=True, text=True)
    assert failed.returncode != 0 and "cannot create private query cache" in failed.stderr

    # Privilege handoff execs out of the caller. Allocate only afterwards, so
    # exec does not leak a directory whose EXIT trap never gets to run.
    helpers, admin_tmp = work / "helpers", work / "admin-tmp"
    helpers.mkdir()
    admin_tmp.mkdir()
    for name, contents in (("id", "#!/bin/sh\nprintf '1000\\n'\n"),
                           ("ooonana-run-admin", "#!/bin/sh\nprintf 'handoff' >\"$ADMIN_TRACE\"\n")):
        helpers.joinpath(name).write_text(contents)
        helpers.joinpath(name).chmod(0o755)
    result = subprocess.run(["sh", str(cli), "upgrade"],
        env=dict(env, OOONANA_ROOT="/", PATH=str(helpers) + ":" + env["PATH"],
                 TMPDIR=str(admin_tmp), ADMIN_TRACE=str(work / "admin-trace")), capture_output=True, text=True)
    assert result.returncode == 0 and work.joinpath("admin-trace").read_text() == "handoff", result.stderr
    assert not list(admin_tmp.iterdir()), "Cache allocated before privilege exec"

    # A preview must fetch its own metadata even with no writable system cache.
    # Reuse a local tarball so the test needs neither root nor a network.
    user_cache, system_cache = work / "user-query", work / "missing-system-cache"
    (installed / "beta.pkg").write_bytes((repo / "beta.pkg").read_bytes())
    feed = work / "preview.tar.gz"
    with tarfile.open(feed, "w:gz") as tar:
        tar.add(other, arcname="preview")
    (sources / "extra.repo").write_text(
        f'OOONANA_REPO_NAME="extra"\nOOONANA_REPO_URI="{feed}"\nOOONANA_REPO_KEY="{public}"\n'
    )
    trace = work / "preview-admin"
    preview_env = dict(env, OOONANA_ROOT="/", PATH=str(helpers) + ":" + env["PATH"],
                       ADMIN_TRACE=str(trace), OOONANA_CACHE_DIR=str(system_cache),
                       XDG_CACHE_HOME=str(user_cache))
    result = subprocess.run(["sh", str(cli), "upgrade", "--dry-run"],
                            env=preview_env, capture_output=True, text=True)
    assert result.returncode == 0 and "would upgrade beta" in result.stdout, result
    assert not system_cache.exists() and not trace.exists()
    private = user_cache / "ooonana/package-queries"
    assert private.stat().st_mode & 0o777 == 0o700
    assert (private / "repos/extra/CURRENT").is_file()

    # Minimal WSL and USB images may only expose cmp as a BusyBox applet.
    # Exercise both outcomes with no external commands on PATH.
    current = private / "repos/extra/CURRENT"
    system = system_cache / "repos/extra/CURRENT"
    system.parent.mkdir(parents=True)
    os.utime(current, (100, 100))
    probe = work / "cache-probe.sh"
    probe.write_text(cli.read_text().rsplit('\nmain "$@"', 1)[0] + '''
SYSTEM_QUERY_CACHE="$1"
CACHE_DIR="$2"
PATH=/no-commands
if query_cache_stale extra; then echo stale; else echo current; fi
''')
    for content, expected in ((current.read_text(), "current"), ("a" * 64 + "\n", "stale")):
        system.write_text(content)
        result = subprocess.run(["sh", str(probe), str(system_cache), str(private)],
                                env=env, capture_output=True, text=True, check=True)
        assert not result.stderr and result.stdout.strip() == expected, result

    # Legacy Core installs could inherit mode 0600. Never chmod other records.
    for name in ("ooonana-core", "ooonana-core-runtime", "unrelated"):
        record = installed / f"{name}.pkg"
        record.write_text((installed / "beta.pkg").read_text().replace("beta", name))
        record.chmod(0o600)
    query("update")
    for name in ("ooonana-core", "ooonana-core-runtime", "unrelated"):
        assert (installed / f"{name}.pkg").stat().st_mode & 0o777 == (0o600 if name == "unrelated" else 0o644)

print("ok cli-query-fast: cold/warm/external queries; indexed upgrades; integrity checks; cleanup")
