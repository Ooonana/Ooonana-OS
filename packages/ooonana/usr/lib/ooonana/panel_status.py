"""Feed Polybar status labels when a backend reports a change."""
import os
import shutil
import signal
import subprocess
import sys

import gi
from gi.repository import Gio, GLib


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


class Label:
    def __init__(self, kind, command, loop):
        self.kind = kind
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
        if self.kind == "audio" and text.endswith(" --"):
            text = ""
        if self.kind == "wifi" and not text:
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


class EventStream:
    def __init__(self, command, received, lost):
        launcher = Gio.SubprocessLauncher.new(
            Gio.SubprocessFlags.STDOUT_PIPE | Gio.SubprocessFlags.STDERR_SILENCE)
        launcher.setenv("LC_ALL", "C", True)
        self.process = launcher.spawnv(command)
        self.reader = Gio.DataInputStream.new(self.process.get_stdout_pipe())
        self.cancel = Gio.Cancellable()
        self.received = received
        self.lost = lost
        self.read()

    def read(self):
        self.reader.read_line_async(GLib.PRIORITY_DEFAULT, self.cancel, self.line_ready)

    def line_ready(self, reader, result):
        if self.cancel.is_cancelled():
            return
        try:
            line, _length = reader.read_line_finish_utf8(result)
        except GLib.Error:
            line = None
        if line is None:
            self.close()
            self.lost()
            return
        self.received(line)
        self.read()

    def close(self):
        self.cancel.cancel()
        self.process.force_exit()


class AudioEvents:
    def __init__(self, changed):
        self.changed = changed
        self.pactl = shutil.which("pactl")
        self.alsactl = shutil.which("alsactl")
        self.pulse = self.alsa = None
        self.retry = 0
        self.connect()

    @staticmethod
    def open_stream(command, received, lost):
        try:
            return EventStream(command, received, lost)
        except GLib.Error:
            return None

    def reconnect_later(self):
        if not self.retry and (self.pactl or (self.alsactl and self.alsa is None)):
            self.retry = GLib.timeout_add_seconds(RECONNECT_SECONDS, self.connect)

    def connect(self):
        self.retry = 0
        if self.pactl and query([self.pactl, "info"]).returncode == 0:
            self.pulse = self.open_stream([self.pactl, "subscribe"], self.pulse_event, self.pulse_lost)
        if self.pulse:
            if self.alsa:
                self.alsa.close()
                self.alsa = None
            self.changed()
        else:
            self.watch_alsa()
            self.reconnect_later()
        return GLib.SOURCE_REMOVE

    def pulse_event(self, line):
        # Each snapshot creates its own Pulse client events. Read only events
        # that can change the default route or the visible sink state.
        facility = line.partition(" on ")[2].partition(" #")[0]
        if line.startswith("Event '") and facility in ("sink", "server", "card"):
            self.changed()

    def watch_alsa(self):
        if self.alsa is None and self.alsactl:
            self.alsa = self.open_stream([self.alsactl, "monitor"], self.alsa_event, self.alsa_lost)

    def alsa_event(self, line):
        if line.startswith("node "):
            self.changed()

    def pulse_lost(self):
        self.pulse = None
        self.watch_alsa()
        self.reconnect_later()
        self.changed()

    def alsa_lost(self):
        self.alsa = None
        self.reconnect_later()
        self.changed()

    def close(self):
        if self.retry:
            GLib.source_remove(self.retry)
        for stream in (self.pulse, self.alsa):
            if stream:
                stream.close()


def main(kind, command):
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
    label = Label(kind, command, loop)
    watcher = WifiEvents(label.changed) if kind == "wifi" else AudioEvents(label.changed)
    try:
        label.changed()
        loop.run()
    finally:
        watcher.close()


if __name__ == "__main__":
    main(*sys.argv[1:])
