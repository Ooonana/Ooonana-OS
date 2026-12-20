"""Decode Dunst history without treating notification text as markup or commands."""

import html
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import time
from ui_preferences import read_json, write_json


def read_history():
    # dunstctl history requires systemd's busctl, absent on our BusyBox desktop.
    try:
        from gi.repository import Gio, GLib

        bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
        result = bus.call_sync(
            "org.freedesktop.Notifications", "/org/freedesktop/Notifications",
            "org.dunstproject.cmd0", "NotificationListHistory", None,
            GLib.VariantType.new("(aa{sv})"), Gio.DBusCallFlags.NONE, 3000, None,
        )
        return 0, json.dumps(result.unpack())
    except Exception as exc:
        return 1, str(exc)


def plain_text(value, limit):
    text = html.unescape(re.sub(r"<[^>]*>", "", str(value or "")))
    return text[:limit]


def parse_history(text):
    if len(text) > 2_000_000:
        return []
    try:
        payload = json.loads(text)
    except (ValueError, TypeError, RecursionError):
        return []

    def unwrap(value, depth=0):
        if depth > 12:
            return None
        if isinstance(value, dict):
            if "type" in value and "data" in value:
                return unwrap(value["data"], depth + 1)
            return {key: unwrap(item, depth + 1) for key, item in value.items()}
        if isinstance(value, list):
            return [unwrap(item, depth + 1) for item in value]
        return value

    records = []
    seen = set()

    def collect(value):
        if isinstance(value, list):
            for item in value:
                collect(item)
        elif isinstance(value, dict) and "summary" in value:
            try:
                identifier = int(value.get("id", 0))
                timestamp = max(0, int(value.get("timestamp", 0)))
            except (ValueError, TypeError):
                return
            if identifier <= 0 or identifier in seen:
                return
            seen.add(identifier)
            records.append({
                "id": identifier, "timestamp": timestamp,
                "app": plain_text(value.get("appname"), 128) or "Desktop app",
                "summary": plain_text(value.get("summary"), 256) or "Notification",
                "body": plain_text(value.get("body"), 4096),
            })
        elif isinstance(value, dict):
            for item in value.values():
                collect(item)

    collect(unwrap(payload))
    return sorted(records, key=lambda record: record["timestamp"], reverse=True)[:80]


def notification_age(timestamp, now=None):
    if timestamp <= 0:
        return "Saved"
    seconds = max(0, int((time.monotonic() if now is None else now) - timestamp / 1_000_000))
    if seconds < 60:
        return "Just now"
    if seconds < 3600:
        return f"{seconds // 60}m ago"
    return f"{seconds // 3600}h ago"


def record_key(record):
    value = [record.get(key, "") for key in ("id", "timestamp", "app", "summary", "body")]
    return hashlib.sha256(json.dumps(value, ensure_ascii=False).encode("utf-8")).hexdigest()


def remove_live_notification(record):
    """Validate displayed content and address the same daemon's unique bus name."""
    try:
        from gi.repository import Gio, GLib

        bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
        owner = bus.call_sync(
            "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "GetNameOwner",
            GLib.Variant("(s)", ("org.freedesktop.Notifications",)), GLib.VariantType.new("(s)"),
            Gio.DBusCallFlags.NONE, 3000, None,
        ).unpack()[0]
        history = bus.call_sync(
            owner, "/org/freedesktop/Notifications", "org.dunstproject.cmd0", "NotificationListHistory",
            None, GLib.VariantType.new("(aa{sv})"), Gio.DBusCallFlags.NO_AUTO_START, 3000, None,
        )
        if not any(record_key(item) == record_key(record) for item in parse_history(json.dumps(history.unpack()))):
            return 2, "Message changed or disappeared. Review refreshed history before removing."
        bus.call_sync(
            owner, "/org/freedesktop/Notifications", "org.dunstproject.cmd0", "NotificationRemoveFromHistory",
            GLib.Variant("(u)", (record["id"],)), None, Gio.DBusCallFlags.NO_AUTO_START, 3000, None,
        )
        return 0, ""
    except Exception as exc:
        return 1, str(exc)


class NotificationState:
    def __init__(self, directory=None):
        self.directory = Path(directory) if directory else Path(os.environ.get("XDG_STATE_HOME", str(Path.home() / ".local/state"))) / "ooonana"
        self.seen_path = self.directory / "notification-read.json"
        self.archive_path = self.directory / "notification-history.json"

    def seen(self):
        values = read_json(self.seen_path, [])
        return set(value for value in values[:500] if isinstance(value, str) and re.fullmatch(r"[0-9a-f]{64}", value)) if isinstance(values, list) else set()

    def mark_read(self, records):
        keys = [record_key(record) for record in records]
        write_json(self.seen_path, list(dict.fromkeys(keys + sorted(self.seen())))[:500])

    def unread(self, records):
        seen = self.seen()
        return sum(record_key(record) not in seen for record in records)

    def archive(self):
        values = read_json(self.archive_path, [])
        if not isinstance(values, list):
            return []
        result = []
        for value in values[:80]:
            if not isinstance(value, dict):
                continue
            if not isinstance(value.get("id"), int) or value["id"] <= 0 or not isinstance(value.get("timestamp"), int):
                continue
            if not all(isinstance(value.get(key), str) for key in ("app", "summary", "body")):
                continue
            result.append({"id": value["id"], "timestamp": value["timestamp"], "app": value["app"][:128], "summary": value["summary"][:256], "body": value["body"][:4096]})
        return result

    def snapshot(self, live, remember):
        """Read-only view remains available when saving presentation state fails."""
        live = live[:80]
        if not remember:
            return [{**record, "archived": False} for record in live]
        keys = {record_key(record) for record in live}
        previous = [record for record in self.archive() if record_key(record) not in keys]
        merged = (live + previous)[:80]
        return [{**record, "archived": record_key(record) not in keys} for record in merged]

    def merge(self, live, remember):
        records = self.snapshot(live, remember)
        if remember:
            write_json(self.archive_path, [{key: value for key, value in record.items() if key != "archived"}
                                           for record in records])
        return records

    def forget(self, record):
        key = record_key(record)
        write_json(self.archive_path, [item for item in self.archive() if record_key(item) != key])

    def clear_saved(self):
        self.archive_path.unlink(missing_ok=True)


def bounded_badge_count(value):
    # Never parse arbitrarily long integers or non-ASCII digit lookalikes.
    if not value or not value.isascii() or not value.isdecimal():
        return 0
    significant = value.lstrip("0")
    return 1000 if len(significant) > 3 else int(significant or "0")


def read_queue_properties():
    try:
        from gi.repository import Gio, GLib

        bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
        reply = bus.call_sync(
            "org.freedesktop.Notifications", "/org/freedesktop/Notifications",
            "org.freedesktop.DBus.Properties", "GetAll",
            GLib.Variant("(s)", ("org.dunstproject.cmd0",)), GLib.VariantType.new("(a{sv})"),
            Gio.DBusCallFlags.NO_AUTO_START, 1500, None,
        )
        return reply.unpack()[0]
    except ImportError:
        return {}
    except Exception:
        return None


def notification_badge():
    def query(*arguments):
        try:
            result = subprocess.run(["dunstctl", *arguments], text=True, capture_output=True, timeout=2)
            return result.stdout.strip() if result.returncode == 0 else ""
        except (OSError, subprocess.SubprocessError):
            return ""

    properties = read_queue_properties()
    if properties is None:
        return "%{T2}\uf0f3%{T-} --"
    paused = properties.get("paused")
    if paused is True or (paused is not False and query("is-paused") == "true"):
        return "%{T2}\uf1f6%{T-} DND"
    count = 0
    if properties.get("historyLength") != 0:
        rc, history = read_history()
        if rc != 0:
            return "%{T2}\uf0f3%{T-} --"
        count = NotificationState().unread(parse_history(history))
    for queue in ("displayed", "waiting"):
        length = properties.get(f"{queue}Length")
        if type(length) is not int or length < 0:
            length = bounded_badge_count(query("count", queue))
        count = min(1000, count + length)
    return "%{T2}\uf0f3%{T-}" + (" 999+" if count > 999 else f" {count}" if count else "")


def watch_badge():
    """Follow Dunst without reloading Python and GIO for each panel update."""
    import sys
    from gi.repository import Gio, GLib
    loop = GLib.MainLoop()
    bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
    service = "org.freedesktop.Notifications"
    path = "/org/freedesktop/Notifications"
    pending = False
    last = None

    def refresh():
        nonlocal pending, last
        pending = False
        text = notification_badge()
        if text != last:
            try:
                print(text, flush=True)
            except BrokenPipeError:
                loop.quit()
            last = text
        return False

    def changed(*_args):
        nonlocal pending
        if not pending:
            pending = True
            GLib.timeout_add(120, refresh)

    for interface, member in (("org.freedesktop.DBus.Properties", "PropertiesChanged"),
                              (service, "NotificationClosed")):
        bus.signal_subscribe(service, interface, member, path, None,
                             Gio.DBusSignalFlags.NONE, changed)
    bus.signal_subscribe("org.freedesktop.DBus", "org.freedesktop.DBus", "NameOwnerChanged",
                         "/org/freedesktop/DBus", service, Gio.DBusSignalFlags.NONE, changed)
    bus.connect("closed", lambda *_: loop.quit())
    # When the panel restarts on a theme switch, a quiet watcher would
    # otherwise never write to its closed pipe and could outlive the bar.
    GLib.io_add_watch(sys.stdout.fileno(), GLib.PRIORITY_DEFAULT, GLib.IO_HUP | GLib.IO_ERR,
                      lambda *_: (loop.quit(), GLib.SOURCE_REMOVE)[1])
    # Follow atomic renames as well as in-place writes. The first notification
    # may arrive before the notification center has created its state directory.
    state = NotificationState()
    monitor = None
    try:
        state.directory.mkdir(mode=0o700, parents=True, exist_ok=True)
        monitor = Gio.File.new_for_path(str(state.seen_path)).monitor_file(Gio.FileMonitorFlags.NONE, None)
        monitor.connect("changed", changed)
    except (OSError, GLib.Error):
        pass

    def reconcile():
        changed()
        return True

    # Some older daemons omit property signals when replacing an existing item.
    GLib.timeout_add_seconds(60, reconcile)
    changed()
    loop.run()


if __name__ == "__main__":
    import sys
    if "--watch" in sys.argv:
        watch_badge()
        raise SystemExit(0)
    if "--badge" in sys.argv:
        print(notification_badge())
        raise SystemExit(0)
    rc, text = read_history()
    print(text)
    raise SystemExit(rc)
