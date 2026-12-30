"""Feed Polybar status labels when a backend reports a change."""
import os
import shutil
import signal
import subprocess
import sys



NETWORK_MANAGER = "org.freedesktop.NetworkManager"
WIFI_PROPERTIES = {
    NETWORK_MANAGER: {"WirelessEnabled", "WirelessHardwareEnabled", "NetworkingEnabled", "ActiveConnections", "Devices"},
    NETWORK_MANAGER + ".Connection.Active": {"Id", "Type", "State"},
}
RECONNECT_SECONDS = 15


def query(command):
    # Bound status reads even if a service is stuck. Timeout also covers the
    # pipelines started by the one-shot status helpers.
    return subprocess.run(["timeout", "-k", "1", "3", *command], stdin=subprocess.DEVNULL,
                          stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, check=False)


class WifiLabel:
    def __init__(self, command, loop):
        self.command = command
        self.loop = loop
        self.pending = False
        self.last = None

    def changed(self):
        if not self.pending:
            self.pending = True
            GLib.timeout_add(150, self.refresh)

    def refresh(self):
        self.pending = False
        result = query([self.command])
        text = result.stdout.decode("utf-8", "replace").partition("\n")[0].rstrip("\r")
        if not text:
            text = "\uf1eb --"
        if text != self.last:
            self.last = text
            try:
                print(text, flush=True)
            except BrokenPipeError:
                self.loop.quit()
        return GLib.SOURCE_REMOVE


class WifiEvents:
    def __init__(self, changed):
        self.changed = changed
        self.watch = 0
        self.retry = 0
        self.connection = None
        self.subscriptions = []
        self.connect()

    def connect(self):
        self.retry = 0
        if self.watch:
            Gio.bus_unwatch_name(self.watch)
        self.watch = Gio.bus_watch_name(Gio.BusType.SYSTEM, NETWORK_MANAGER, Gio.BusNameWatcherFlags.NONE,
                                        self.appeared, self.vanished)
        return GLib.SOURCE_REMOVE

    def unsubscribe(self):
        if self.connection:
            for subscription in self.subscriptions:
                self.connection.signal_unsubscribe(subscription)
        self.connection = None
        self.subscriptions.clear()

    def appeared(self, connection, _name, owner):
        self.unsubscribe()
        self.connection = connection
        for interface in WIFI_PROPERTIES:
            self.subscriptions.append(connection.signal_subscribe(
                owner, "org.freedesktop.DBus.Properties", "PropertiesChanged", None, interface,
                Gio.DBusSignalFlags.NONE, self.property_changed))
        self.changed()

    def vanished(self, connection, _name):
        self.unsubscribe()
        self.changed()
        # A running bus reports NetworkManager's return through its name watch.
        if connection is None and not self.retry:
            self.retry = GLib.timeout_add_seconds(RECONNECT_SECONDS, self.connect)

    def property_changed(self, _bus, _sender, _path, _iface, _signal, parameters):
        interface, changed, invalidated = parameters.unpack()
        watched = WIFI_PROPERTIES[interface]
        if watched.intersection(changed) or watched.intersection(invalidated):
            self.changed()

    def close(self):
        self.unsubscribe()
        Gio.bus_unwatch_name(self.watch)
        if self.retry:
            GLib.source_remove(self.retry)


def watch_audio(command):
    """One poll loop for Pulse/ALSA streams. Audio has no GLib or DBus dependency."""
    import select
    import time

    pulse, alsa = shutil.which("pactl"), shutil.which("alsactl")
    poll = select.poll()
    output = sys.stdout.fileno()
    poll.register(output, select.POLLHUP | select.POLLERR)
    child = None
    using_pulse = False
    buffer = b""
    retry = refresh = 0.0
    last = None

    def close():
        nonlocal child, buffer
        if child is not None:
            poll.unregister(child.stdout)
            child.stdout.close()
            if child.poll() is None:
                child.kill()
            child.wait()
            child = None
        buffer = b""

    def connect(*, fallback=False):
        nonlocal child, retry, using_pulse
        ready = not fallback and pulse and query([pulse, "info"]).returncode == 0
        retry = None
        if not ready and pulse:
            retry = time.monotonic() + RECONNECT_SECONDS
        if child is not None and not ready:
            return False  # Keep the active ALSA monitor without resampling.
        close()
        for program, option in ((pulse if ready else None, "subscribe"), (alsa, "monitor")):
            if not program:
                continue
            try:
                child = subprocess.Popen([program, option], env=dict(os.environ, LC_ALL="C"),
                                         stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                                         stderr=subprocess.DEVNULL)
            except OSError:
                retry = time.monotonic() + RECONNECT_SECONDS
                continue
            using_pulse = option == "subscribe"
            poll.register(child.stdout, select.POLLIN)
            break
        return True

    def stop(*_args):
        raise SystemExit(0)

    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)
    try:
        while True:
            if retry is not None and time.monotonic() >= retry:
                if connect():
                    refresh = time.monotonic() + 0.15
            if refresh is not None and time.monotonic() >= refresh:
                refresh = None
                text = query([command]).stdout.decode("utf-8", "replace").partition("\n")[0].rstrip("\r")
                if text.endswith(" --"):
                    text = ""
                if text != last:
                    print(text, flush=True)
                    last = text
            deadline = min((t for t in (retry, refresh) if t is not None), default=None)
            delay = None if deadline is None else max(0, int((deadline - time.monotonic()) * 1000) + 1)
            for fd, _ in poll.poll(delay):
                if fd == output:
                    return
                chunk = os.read(fd, 16384)
                if not chunk:
                    close()
                    # Fall back immediately on Pulse loss. Avoid spinning on
                    # a missing ALSA device or a server that closes subscribe.
                    if using_pulse:
                        connect(fallback=True)
                    else:
                        retry = time.monotonic() + RECONNECT_SECONDS
                    refresh = time.monotonic() + 0.15
                    continue
                *lines, buffer = (buffer + chunk).split(b"\n")
                buffer = buffer[:4096]
                if refresh is None and any(audio_event(line, using_pulse) for line in lines):
                    refresh = time.monotonic() + 0.15
    except BrokenPipeError:
        sys.stdout = None
    finally:
        close()


def audio_event(line, pulse):
    if not pulse:
        return line.startswith(b"node ")
    # Ignore the client events caused by our own volume queries.
    return line.startswith(b"Event '") and line.partition(b" on ")[2].partition(b" #")[0] in (
        b"sink", b"server", b"card")


def main(kind, command):
    if kind == "audio":
        return watch_audio(command)
    global Gio, GLib
    import gi
    from gi.repository import Gio, GLib
    loop = GLib.MainLoop()
    try:
        gi.require_version("GLibUnix", "2.0")
        from gi.repository import GLibUnix
        add_signal = GLibUnix.signal_add
    except (AttributeError, ImportError, ValueError):
        add_signal = GLib.unix_signal_add

    def stop(*_args):
        loop.quit()
        return GLib.SOURCE_REMOVE

    for sig in (signal.SIGINT, signal.SIGTERM):
        add_signal(GLib.PRIORITY_DEFAULT, sig, stop)
    # A crashed bar may close the pipe without signaling its script.
    GLib.io_add_watch(sys.stdout.fileno(), GLib.PRIORITY_DEFAULT, GLib.IO_ERR | GLib.IO_HUP,
                      stop)
    label = WifiLabel(command, loop)
    watcher = WifiEvents(label.changed)
    try:
        label.changed()
        loop.run()
    finally:
        watcher.close()


if __name__ == "__main__":
    main(*sys.argv[1:])
