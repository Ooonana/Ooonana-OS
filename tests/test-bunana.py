#!/usr/bin/env python3
"""Record requests in a private PATH. Never call real power commands."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory() as folder:
    base = Path(folder)
    script = base / "bunana"
    source = (root / "packages/ooonana/usr/bin/bunana").read_text()
    source = source.replace("/bin/busybox", "./busybox").replace("/sbin/poweroff", "./poweroff")
    source = source.replace("/sbin/reboot", "./reboot")
    source = source.replace("PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin", "PATH=.")
    assert "/sbin/" not in source and "/bin/busybox" not in source and "PATH=." in source
    script.write_text(source)
    for name in ("id", "cat", "busybox", "sync", "reboot", "poweroff", "ooonana-run-admin"):
        stub = base / name
        stub.write_text("""#!/bin/sh
case "${0##*/}" in
  id) echo "${UID_STUB:-0}" ;;
  cat) exec /bin/cat ;;
  *) echo "${0##*/} $*" >> trace
     case "${0##*/}" in
       sync) exit "${SYNC_STATUS:-0}" ;;
       ooonana-run-admin) exit 0 ;;
       *) exit "${POWER_STATUS:-0}" ;;
     esac ;;
esac
""")
        stub.chmod(0o755)

    def request(args, expected, status=0, **env):
        trace = base / "trace"
        trace.write_text("")
        result = subprocess.run(["/bin/sh", "./bunana", *args.split()], cwd=base, env=env,
                                capture_output=True, text=True, timeout=3)
        assert result.returncode == status, (args, result)
        lines = [line.strip() for line in trace.read_text().splitlines()]
        assert lines == expected, (args, lines)

    for flag, command in (("--shutdown", "poweroff"), ("--restart", "reboot"), ("--reboot", "reboot")):
        request(flag, ["sync", command])
        request(flag, ["sync", command, "busybox " + command], 1, POWER_STATUS="1")
        for force in ("-f", "--force"):
            for args in (flag + " " + force, force + " " + flag):
                request(args, ["sync", "busybox " + command + " -f"])
                request(args, ["sync"], 1, SYNC_STATUS="1")
                request(args, ["ooonana-run-admin ./bunana " + args], UID_STUB="1000")
    for invalid in ("--force", "-f", "--restart --shutdown", "--reboot -f -f", "--shutdown --bad", "--restart -n"):
        request(invalid, [], 2)
print("BUNANA_FLAGS_OK")
