#!/usr/bin/env python3
"""Supervise desktop startup until its own i3 socket responds."""
import os
from pathlib import Path
import signal
import socket
import struct
import subprocess
import sys
import tempfile
import time


SESSION_SIGNALS = {signal.SIGCHLD, signal.SIGTERM, signal.SIGHUP, signal.SIGINT}


STEP = {
    "bus": ("Display ready", "Starting session bus", "Session bus failed"),
    "prepare": ("Display and session bus ready", "Preparing desktop", "Desktop setup failed"),
    "i3": ("Display and session bus ready", "Starting desktop", "i3 failed to start"),
}


class DesktopLaunch:
    def __init__(self, gtk, glib, command, environment, directory):
        self.gtk, self.glib = gtk, glib
        self.command, self.environment = command, environment
        self.status = directory / "status"
        self.socket = directory / "i3.sock"
        self.log = directory / "startup.log"
        self.child = None
        self.socket_lookup = None
        self.probe = None
        self.result = 1
        self.stage = "bus"

        self.window = gtk.Window(title="Ooonana desktop")
        self.window.set_default_size(410, 192)
        self.window.set_position(gtk.WindowPosition.CENTER)
        self.window.set_border_width(24)
        self.window.connect("delete-event", self.close)
        box = gtk.Box(orientation=gtk.Orientation.VERTICAL, spacing=12)
        self.window.add(box)
        self.title = gtk.Label(xalign=0)
        box.pack_start(self.title, False, False, 0)
        self.detail = gtk.Label(xalign=0, wrap=True, selectable=True)
        box.pack_start(self.detail, True, True, 0)
        self.retry = gtk.Button(label="Retry desktop")
        self.retry.connect("clicked", self.start)
        self.retry.get_style_context().add_class("suggested-action")
        box.pack_start(self.retry, False, False, 0)
        self.window.show_all()
        self.retry.hide()

    def close(self, *_):
        self.gtk.main_quit()
        return True

    def message(self, title, detail):
        self.title.set_markup(f'<span size="large" weight="bold">{title}</span>')
        self.detail.set_text(detail)
        print(f"Ooonana desktop: {title}", file=sys.stderr, flush=True)

    def stop(self):
        for process in (self.socket_lookup, self.probe):
            if process is not None:
                if process.poll() is None:
                    process.kill()
                process.communicate()
        self.socket_lookup = self.probe = None
        if self.child is None or self.child.poll() is not None:
            return
        # The session leader is our un-reaped child. Never signal by name.
        try:
            os.killpg(self.child.pid, signal.SIGTERM)
            self.child.wait(timeout=2)
        except subprocess.TimeoutExpired:
            os.killpg(self.child.pid, signal.SIGKILL)
            self.child.wait()
        except ProcessLookupError:
            self.child.wait()

    def start(self, button=None):
        self.stop()
        if button is not None and self.stage == "bus":
            for name in ("DBUS_SESSION_BUS_ADDRESS", "DBUS_SESSION_BUS_PID",
                         "DBUS_SESSION_BUS_WINDOWID", "OOONANA_DBUS_SESSION"):
                self.environment.pop(name, None)
        self.stage = "bus"
        self.status.unlink(missing_ok=True)
        self.socket.unlink(missing_ok=True)
        self.retry.hide()
        self.message(STEP["bus"][1], STEP["bus"][0])
        environment = dict(self.environment, OOONANA_LAUNCH_STATUS=str(self.status),
                           OOONANA_LAUNCH_SOCKET=str(self.socket))
        try:
            with self.log.open("wb") as log:
                self.child = subprocess.Popen(self.command, env=environment, start_new_session=True,
                                              stdout=log, stderr=log)
        except OSError as error:
            self.failure(str(error))
            return
        self.deadline = time.monotonic() + 20
        self.glib.timeout_add(160, self.check)

    def failure(self, reason):
        self.stop()
        lines = []
        if self.log.is_file():
            with self.log.open("rb") as log:
                log.seek(max(0, self.log.stat().st_size - 512))
                lines = log.read().decode("utf-8", errors="replace").strip().splitlines()
        detail = lines[-1][:220] if lines else reason
        description = f"{STEP[self.stage][0]}. {detail}"
        if self.stage == "bus" and self.environment.get("DBUS_SESSION_BUS_ADDRESS"):
            description += "\nRetry starts a private session bus."
        self.message(STEP[self.stage][2], description)
        if lines:
            print(detail, file=sys.stderr, flush=True)
        self.window.show()
        self.retry.show()
        self.retry.grab_focus()
        return False

    def i3_socket_path(self):
        if self.socket.is_socket():
            return self.socket
        # An explicit ipc-socket in the user's config overrides I3SOCK.
        if self.socket_lookup is None:
            environment = self.environment.copy()
            environment.pop("I3SOCK", None)
            self.socket_lookup = subprocess.Popen(["i3", "--get-socketpath"], env=environment,
                                                  stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
        elif self.socket_lookup.poll() is not None:
            output, _ = self.socket_lookup.communicate()
            self.socket_lookup = None
            if output.strip():
                return Path(os.fsdecode(output.strip()))
        return None

    def socket_owned(self, path):
        try:
            with socket.socket(socket.AF_UNIX) as client:
                client.settimeout(0.15)
                client.connect(str(path))
                peer = client.getsockopt(socket.SOL_SOCKET, socket.SO_PEERCRED, struct.calcsize("3i"))
                pid, _, _ = struct.unpack("3i", peer)
                return os.getsid(pid) == self.child.pid
        except OSError:
            return False

    def check(self):
        if self.status.is_file():
            stage = self.status.read_text().strip()
            if stage in STEP and stage != self.stage:
                self.stage = stage
                self.deadline = time.monotonic() + 20
                self.message(STEP[stage][1], STEP[stage][0])
        if self.child.poll() is not None:
            return self.failure(f"Desktop session exited with status {self.child.returncode}")
        if time.monotonic() >= self.deadline:
            return self.failure("Startup timed out")
        if self.stage != "i3":
            return True
        if self.probe is None:
            try:
                path = self.i3_socket_path()
                if path is not None and self.socket_owned(path):
                    self.probe = subprocess.Popen(["i3-msg", "-s", str(path), "-t", "get_version"],
                                                  stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            except OSError as error:
                return self.failure(str(error))
            return True
        result = self.probe.poll()
        if result is None:
            return True
        self.probe = None
        if result != 0:
            return True
        self.message("Desktop ready", "i3 responded")
        # Drop GTK, fonts and the display connection while keeping the same
        # session parent PID. Only the failure path needs to load GTK again.
        # Carry shutdown requests across exec until the new waiter is ready.
        previous = signal.pthread_sigmask(signal.SIG_BLOCK, SESSION_SIGNALS)
        try:
            os.execve(sys.executable, [sys.executable, __file__, "--supervise",
                      str(self.child.pid), str(self.status.parent), *self.command], self.environment)
        except OSError as error:
            signal.pthread_sigmask(signal.SIG_SETMASK, previous)
            # A concurrent upgrade may temporarily prevent exec. Keep the
            # working desktop running even if the lightweight handoff fails.
            print(f"Desktop supervisor: {error}", file=sys.stderr)
            self.window.hide()
            self.glib.child_watch_add(self.child.pid, self.session_ended)
            return False

    def session_ended(self, _pid, status):
        self.child.returncode = os.waitstatus_to_exitcode(status)
        if self.child.returncode:
            return self.failure(f"i3 exited with status {self.child.returncode}")
        self.result = 0
        self.close()


def supervise(pid, directory):
    """Wait without polling. Only signal our own unreaped session leader."""
    if pid <= 1 or directory.parent != Path("/tmp") or not directory.name.startswith("ooonana-launch-"):
        raise ValueError("Invalid session")
    if directory.is_symlink() or directory.stat().st_uid != os.getuid():
        raise ValueError("Invalid session directory")
    previous = signal.pthread_sigmask(signal.SIG_BLOCK, SESSION_SIGNALS)
    stopping = None
    try:
        while True:
            # waitpid also rejects callers passing an unrelated PID.
            ended, status = os.waitpid(pid, os.WNOHANG)
            if ended:
                break
            if stopping is None:
                number = signal.sigwait(SESSION_SIGNALS)
                if number == signal.SIGCHLD:
                    continue
                stopping = number
                action = signal.SIGTERM
            else:
                if signal.sigtimedwait({signal.SIGCHLD}, 2) is not None:
                    continue
                action = signal.SIGKILL
            try:
                os.killpg(pid, action)
            except ProcessLookupError:
                pass
    finally:
        signal.pthread_sigmask(signal.SIG_SETMASK, previous)
    result = os.waitstatus_to_exitcode(status)
    for name in ("startup.log", "status", "i3.sock"):
        (directory / name).unlink(missing_ok=True)
    try:
        directory.rmdir()
    except OSError:
        pass
    return (128 + stopping if stopping else result), bool(stopping)


def main():
    command = sys.argv[1:]
    failure = None
    if command[:1] == ["--supervise"]:
        result, stopped = supervise(int(command[1]), Path(command[2]))
        if stopped or result == 0:
            return result
        # The retry UI and any replacement session need normal signal handling.
        signal.pthread_sigmask(signal.SIG_UNBLOCK, SESSION_SIGNALS)
        command = command[3:]
        failure = f"i3 exited with status {result}"
    environment = os.environ.copy()
    os.environ["GDK_BACKEND"] = "x11"
    import gi
    gi.require_version("Gtk", "3.0")
    from gi.repository import GLib, Gtk
    try:
        gi.require_version("GLibUnix", "2.0")
        from gi.repository import GLibUnix
        add_signal = GLibUnix.signal_add
    except (AttributeError, ImportError, ValueError):
        add_signal = GLib.unix_signal_add

    ok, _ = Gtk.init_check(None)
    if not ok:
        print("Ooonana desktop: Display failed. Check X11, then run start-ooonana-i3 to retry.", file=sys.stderr)
        return 1

    with tempfile.TemporaryDirectory(prefix="ooonana-launch-", dir="/tmp") as directory:
        launch = DesktopLaunch(Gtk, GLib, command, environment, Path(directory))

        def interrupted(number):
            launch.result = 128 + number
            launch.close()
            return False

        for number in (signal.SIGINT, signal.SIGHUP, signal.SIGTERM):
            add_signal(GLib.PRIORITY_DEFAULT, number, interrupted, number)
        try:
            if failure:
                launch.stage = "i3"
                launch.failure(failure)
            else:
                launch.start()
            Gtk.main()
            return launch.result
        finally:
            launch.stop()


if __name__ == "__main__":
    raise SystemExit(main())
