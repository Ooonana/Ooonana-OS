#!/usr/bin/env python3
"""Exercise the session prefix and live console handoff without a real X server."""
import os
from pathlib import Path
import pty
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
builder = (ROOT / "scripts/build-full-i3-rootfs.sh").read_text(encoding="utf-8")
session = builder.split('"$ROOTFS/usr/bin/ooonana-i3-session" <<\'EOF\'\n', 1)[1].split("\nEOF", 1)[0]
# Stop before bus, theme, state directories or child daemons. No --user argument
# means the account migration/authority-copy branch cannot run in this fixture.
prefix = session.split("\nexport XDG_CURRENT_DESKTOP=", 1)[0]


class SessionDirectory(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="ooonana-session-cwd-")
        self.addCleanup(self.temporary.cleanup)
        self.base = Path(self.temporary.name)
        self.launch = self.base / "Launch folder"
        self.launch.mkdir()

    def execute(self, home):
        environment = {**os.environ, "CDPATH": str(self.launch)}
        if home is None:
            environment.pop("HOME", None)
        else:
            environment["HOME"] = str(home)
        return subprocess.run(["/bin/sh", "-c", prefix + '\nprintf "%s\\n%s\\n" "$PWD" "$HOME"\n'],
                              cwd=self.launch, env=environment, capture_output=True, text=True, timeout=5)

    def test_home_not_inherited_launch_directory(self):
        for name in ("Home", "Home 한글 with spaces", "Home ; literal $(not-a-command)"):
            with self.subTest(name=name):
                home = self.base / name
                home.mkdir()
                result = self.execute(home)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(result.stdout.splitlines(), [str(home), str(home)])
                self.assertEqual(result.stderr, "")

    def test_unavailable_home_refuses_before_startup(self):
        regular_file = self.base / "Not a directory"
        regular_file.write_text("Owned fixture only\n", encoding="utf-8")
        for home in (None, "", self.base / "Missing", regular_file):
            with self.subTest(home=home):
                result = self.execute(home)
                self.assertNotEqual(result.returncode, 0)
                self.assertIn("desktop home unavailable", result.stderr)
                self.assertEqual(result.stdout, "")


class LiveDesktop(unittest.TestCase):
    def handoff(self, client, extra=""):
        # Limit execution to the desktop branch, with a private terminal and
        # a fake X client. xinit can return 0 for an early client failure.
        with tempfile.TemporaryDirectory() as directory:
            base = Path(directory)
            master, slave = pty.openpty()
            self.addCleanup(os.close, master)
            self.addCleanup(os.close, slave)
            (base / "cmdline").write_text(f"console=tty0 console=ttyS0 ooonana.live=1 {extra}\n")
            launcher = base / "launcher"
            launcher.write_text('#!/bin/sh\n[ -t 0 ] && echo "VT $*"\n' + client)
            launcher.chmod(0o755)
            handoff = builder.split("record_boot_stage login-handoff\n", 1)[1].split("\nEOF", 1)[0]
            self.assertNotIn("start-ooonana-i3", handoff)
            self.assertNotIn("exec /bin/sh", handoff)
            handoff = handoff.replace("/etc/ooonana", "./etc").replace("/run/ooonana/", "./")
            subprocess.run(["/bin/sh", "-c", handoff], cwd=base, timeout=5, check=True)
            code = (ROOT / "packages/ooonana/usr/bin/ooonana-live-console").read_text()
            code = code.replace("/proc/cmdline", "./cmdline").replace("/etc/ooonana", "./etc")
            code = code.replace("/usr/bin/start-ooonana-i3", "./launcher").replace("/run/ooonana/", "./")
            code = code.replace("exec /bin/sh -l", 'echo shell; exit 0')
            def console():
                return subprocess.run(["/bin/sh", "-c", "sleep() { :; }\n" + code], cwd=base,
                                      stdin=slave, capture_output=True, timeout=5, check=True).stdout
            self.assertTrue(console().endswith(b"shell\n"))
            log = base / "desktop.log"
            self.assertEqual(log.stat().st_mode & 0o777, 0o600)
            self.assertEqual(console(), b"shell\n")  # A respawn must not restart X.
            return log.read_text()

    def test_logout_does_not_relaunch(self):
        log = self.handoff('echo "Ooonana desktop: Starting session bus"\necho "Ooonana desktop: Desktop ready"')
        self.assertEqual(log.count("VT --user ooonana"), 1)
        self.assertNotIn("attempt 2", log)

    def test_early_failure_retries_once_and_keeps_both_results(self):
        log = self.handoff('echo "display failed"\nexit 0', "ooonana.persistence=1")
        self.assertEqual(log.count("VT --user ooonana"), 2)
        self.assertEqual(log.count("display failed"), 2)

    def test_session_retry_belongs_to_supervisor(self):
        log = self.handoff('echo "Ooonana desktop: Starting session bus"\nexit 1')
        self.assertEqual(log.count("VT --user ooonana"), 1)
        self.assertIn("Launcher exit status 1", log)


if __name__ == "__main__":
    unittest.main()
