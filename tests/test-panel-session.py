#!/usr/bin/env python3
"""Disposable child processes only: panel reload and multi-display ownership."""
import ast
import hashlib
import json
import importlib.util
import os
from pathlib import Path
import select
import shutil
import subprocess
import sys
import tempfile
import time
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
SUPERVISOR = ROOT / "packages/ooonana/usr/lib/ooonana/panel_session.py"
STATUS = SUPERVISOR.with_name("panel_status.py")
builder = (ROOT / "scripts/build-full-i3-rootfs.sh").read_text(encoding="utf-8")
for kind in ("wifi", "audio"):
    module = builder.split(f"[module/{kind}]\n", 1)[1].split("\n[", 1)[0]
    assert f"exec = ooonana-{kind}-status --watch\n" in module, kind
    assert "tail = true\n" in module and "interval = 5\n" not in module, kind

spec = importlib.util.spec_from_file_location("panel_palette", SUPERVISOR)
palette = importlib.util.module_from_spec(spec); spec.loader.exec_module(palette)
for theme, expected in (("dark", "#1b1f26"), ("light", "#ffffff"), ("glass", "#282d3e")):
    with patch.object(palette, "resolved_theme", return_value=theme):
        colors = palette.palette_environment()
        composited = palette.palette_environment(composited=True)
    assert colors["OOONANA_BAR_BACKGROUND"] == expected
    assert colors["OOONANA_PANEL_WINDOW"] == "polybar-ooonana"
    if theme == "glass":
        assert composited["OOONANA_BAR_BACKGROUND"] == "#b8181b28"
        assert composited["OOONANA_PANEL_WINDOW"] == "ooonana-glass-panel"
    else:
        assert colors == composited


def wait(predicate, message, seconds=8):
    until = time.monotonic() + seconds
    while not predicate():
        assert time.monotonic() < until, message
        time.sleep(0.03)


def stop(process):
    if process is not None and process.poll() is None:
        process.terminate()
        process.wait(timeout=8)


def check_status_watchers():
    try:
        from gi.repository import Gio, GLib
    except ImportError:
        return
    if not shutil.which("dbus-daemon"):
        return

    with tempfile.TemporaryDirectory(prefix="ooonana-status-") as temporary:
        root = Path(temporary)
        script = f"#!{sys.executable}\n" + '''
import os, sys
from pathlib import Path

root = Path(os.environ["STATUS_FIXTURE"])
kind = Path(sys.argv[0]).name
if kind == "pactl" and sys.argv[1] == "info":
    sys.exit(not (root / "pulse-ready").exists())
if kind in ("pactl", "alsactl"):
    with (root / "children").open("a") as log:
        print(os.getpid(), file=log)
    with (root / (kind + ".fifo")).open() as stream:
        for line in stream:
            print(line, end="", flush=True)
else:
    with (root / "samples").open("a") as log:
        print(kind, file=log)
    print((root / (kind + ".state")).read_text())
'''
        for kind in ("wifi", "audio", "pactl", "alsactl"):
            command = root / kind
            command.write_text(script, encoding="utf-8")
            command.chmod(0o755)
        for kind in ("pactl", "alsactl"):
            os.mkfifo(root / (kind + ".fifo"))
        ready = root / "pulse-ready"
        ready.touch()

        def state(kind, text):
            (root / (kind + ".state")).write_text(text, encoding="utf-8")

        state("wifi", "Lab")
        state("audio", "40%")
        bus = subprocess.Popen(["dbus-daemon", "--session", "--nofork", "--print-address=1"],
                               stdout=subprocess.PIPE, text=True)
        if not select.select([bus.stdout], [], [], 5)[0]:
            stop(bus)
            raise AssertionError("Disposable bus did not start")
        address = bus.stdout.readline().strip()
        flags = Gio.DBusConnectionFlags.AUTHENTICATION_CLIENT | Gio.DBusConnectionFlags.MESSAGE_BUS_CONNECTION
        owner = None
        service = "org.freedesktop.NetworkManager"
        env = {**os.environ, "DBUS_SYSTEM_BUS_ADDRESS": address, "STATUS_FIXTURE": str(root),
               "PATH": f"{root}:{os.environ['PATH']}"}
        processes = []

        def name(method, params):
            owner.call_sync("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus",
                            method, params, None, Gio.DBusCallFlags.NONE, 1000, None)

        def properties(interface, values):
            owner.emit_signal(None, "/org/freedesktop/NetworkManager", "org.freedesktop.DBus.Properties",
                              "PropertiesChanged", GLib.Variant("(sa{sv}as)", (interface, values, [])))
            owner.flush_sync(None)

        def label(kind, expected):
            path = root / (kind + ".output")
            wait(lambda: path.read_text(encoding="utf-8").splitlines()[-1:] == [expected],
                 f"{kind} watcher did not display {expected!r}")

        def connect_fifo(kind):
            writer = None

            def open_writer():
                nonlocal writer
                try:
                    writer = os.open(root / (kind + ".fifo"), os.O_WRONLY | os.O_NONBLOCK)
                except OSError:
                    return False
                return True

            wait(open_writer, f"{kind} did not subscribe", seconds=22)
            return os.fdopen(writer, "w", encoding="utf-8")

        def event(stream, line):
            stream.write(line)
            stream.flush()

        try:
            assert address.startswith("unix:"), address
            owner = Gio.DBusConnection.new_for_address_sync(address, flags, None, None)
            name("RequestName", GLib.Variant("(su)", (service, 0)))
            for kind in ("wifi", "audio"):
                with ((root / (kind + ".output")).open("w") as output,
                      (root / (kind + ".diagnostics")).open("w") as diagnostics):
                    processes.append(subprocess.Popen([sys.executable, "-B", str(STATUS), kind, str(root / kind)],
                                                      stdout=output, stderr=diagnostics, env=env))
            label("wifi", "Lab")
            label("audio", "40%")
            with connect_fifo("pactl") as pulse:
                # Watchers should ignore scans and Pulse clients, including their own clients.
                counts = (root / "samples").read_text()
                properties(service + ".AccessPoint", {"Strength": GLib.Variant("y", 60)})
                event(pulse, "Event 'new' on client #12\nEvent 'change' on sink-input #3\n")
                time.sleep(5.3)
                assert (root / "samples").read_text() == counts, "idle watchers sampled again"

                state("wifi", "Guest")
                properties(service, {"ActiveConnections": GLib.Variant("ao", [])})
                label("wifi", "Guest")
                state("wifi", "off")
                properties(service, {"WirelessEnabled": GLib.Variant("b", False)})
                label("wifi", "off")
                state("audio", "muted")
                event(pulse, "Event 'change' on sink #1\n" * 12)
                label("audio", "muted")
                assert (root / "samples").read_text().splitlines().count("audio") == 2, "audio burst repeated probes"
                ready.unlink()
                state("audio", "status --")

            label("audio", "")
            with connect_fifo("alsactl") as alsa:
                state("audio", "ALSA 35%")
                event(alsa, "node hw:0, #7 (2,0,0,Master Playback Volume,0) VALUE\n")
                label("audio", "ALSA 35%")
                state("audio", "65%")
                ready.touch()
                with connect_fifo("pactl") as pulse:
                    label("audio", "65%")
                    state("audio", "70%")
                    event(pulse, "Event 'change' on server #0\n")
                    label("audio", "70%")

            state("wifi", "service offline")
            name("ReleaseName", GLib.Variant("(s)", (service,)))
            label("wifi", "service offline")
            owner.close_sync(None)
            owner = Gio.DBusConnection.new_for_address_sync(address, flags, None, None)
            state("wifi", "service ready")
            name("RequestName", GLib.Variant("(su)", (service, 0)))
            label("wifi", "service ready")
            state("wifi", "Reconnected")
            properties(service, {"WirelessEnabled": GLib.Variant("b", True)})
            label("wifi", "Reconnected")
        finally:
            for process in processes:
                stop(process)
            if owner is not None and not owner.is_closed():
                owner.close_sync(None)
            stop(bus)
            bus.stdout.close()
        wait(lambda: all(not Path(f"/proc/{pid}").exists() for pid in (root / "children").read_text().splitlines()),
             "status watcher left a subscription process running")
        for kind in ("wifi", "audio"):
            diagnostics = (root / (kind + ".diagnostics")).read_text(encoding="utf-8")
            assert not diagnostics, f"{kind} watcher wrote to the panel: {diagnostics}"
    print("ok panel status: idle, event filtering, coalescing, service recovery and child cleanup")


with tempfile.TemporaryDirectory(prefix="ooonana-panel-") as temporary:
    fixture = Path(temporary)
    binary = fixture / "bin"
    binary.mkdir()
    events = fixture / "events.jsonl"
    stub = binary / "polybar"
    stub.write_text(f"#!{sys.executable}\n" + '''
import json, os, signal, sys, time
def record(event):
    with open(os.environ["FIXTURE_EVENTS"], "a") as stream:
        stream.write(json.dumps(dict(event=event, pid=os.getpid(), display=os.environ["DISPLAY"],
                                    bar=sys.argv[-1], left=os.environ.get("OOONANA_PANEL_LEFT"),
                                    wifi=os.environ.get("OOONANA_WIFI_MAX_CHARS"),
                                    background=os.environ.get("OOONANA_BAR_BACKGROUND"))) + "\\n")
def stop(*_):
    record("stop")
    raise SystemExit(0)
signal.signal(signal.SIGTERM, stop)
record("start")
while True:
    time.sleep(0.1)
''')
    stub.chmod(0o755)
    geometry = binary / "ooonana-window-list"
    geometry.write_text(f"#!{sys.executable}\n" + '''
import sys
print("OOONANA_DOCK_WIDTH=524\\nOOONANA_DOCK_OFFSET=378" if sys.argv[-1] == "--dock-geometry"
      else "OOONANA_PANEL_LEFT='task-view media'\\nOOONANA_PANEL_RIGHT='memory power'\\nOOONANA_PANEL_GAP=0\\nOOONANA_MEDIA_MAX_CHARS=10\\nOOONANA_WIFI_MAX_CHARS=10")
''')
    geometry.chmod(0o755)
    environment = {**os.environ, "PATH": str(binary), "FIXTURE_EVENTS": str(events),
                   "XDG_CONFIG_HOME": str(fixture / "config"), "OOONANA_THEME": "dark", "OOONANA_THEME_INHERITED": "dark",
                   "XDG_RUNTIME_DIR": str(fixture / "runtime")}
    # PATH excludes the real native dock; fallback exercises two owned bars.
    first_env = {**environment, "DISPLAY": ":qa-first"}
    second_env = {**environment, "DISPLAY": ":qa-second"}
    first = second = unrelated = None

    def records():
        if not events.exists():
            return []
        return [json.loads(line) for line in events.read_text().splitlines() if line]

    def started(display, bar):
        return [row for row in records() if row["event"] == "start" and row["display"] == display and row["bar"] == bar]

    try:
        unrelated = subprocess.Popen([str(stub), "unrelated"], env=first_env)
        first = subprocess.Popen([sys.executable, "-B", str(SUPERVISOR)], env=first_env)
        second = subprocess.Popen([sys.executable, "-B", str(SUPERVISOR)], env=second_env)
        wait(lambda: len(started(":qa-first", "ooonana-dock")) == 1 and len(started(":qa-second", "ooonana-dock")) == 1,
             "Initial display-scoped bars missing")
        subprocess.run([sys.executable, "-B", str(SUPERVISOR), "--panel-only"], env=first_env, check=True, timeout=5)
        wait(lambda: len(started(":qa-first", "ooonana-dock")) == 2, "Reload failed")
        assert unrelated.poll() is None
        assert len(started(":qa-second", "ooonana")) == 1
        assert len(started(":qa-second", "ooonana-dock")) == 1
        assert all(row["left"] == "task-view media" for row in started(":qa-first", "ooonana"))
        assert all(row["wifi"] == "10" for row in started(":qa-first", "ooonana"))
        first_starts = started(":qa-first", "ooonana") + started(":qa-first", "ooonana-dock")
        assert all(any(row["event"] == "stop" and row["pid"] == start["pid"] for row in records())
                   for start in first_starts[:1])
        stop(first)
        assert unrelated.poll() is None and second.poll() is None
        digest = hashlib.sha256(b":qa-first").hexdigest()[:16]
        endpoint = fixture / "runtime/ooonana" / f"panel-{digest}.sock"
        assert not endpoint.exists()
        stop(second)
        owned = [row for row in records() if row["event"] == "start" and row["bar"] != "unrelated"]
        stopped = {row["pid"] for row in records() if row["event"] == "stop"}
        assert all(row["pid"] in stopped for row in owned), (owned, stopped)
        # Stale endpoint has no PID authority; lock owner replaces only its socket.
        endpoint.write_text("stale socket fixture")
        first = subprocess.Popen([sys.executable, "-B", str(SUPERVISOR), "--panel-only"], env=first_env)
        wait(lambda: len(started(":qa-first", "ooonana")) == 3, "Stale socket recovery failed")
        assert len(started(":qa-first", "ooonana-dock")) == 2
        stop(first)
        # Linux counts encoded bytes in sun_path. Keep reload and cleanup in
        # the same private directory even when the absolute path cannot fit.
        deep = fixture / ("세션" * 20)
        long_env = {**environment, "DISPLAY": ":qa-long", "XDG_RUNTIME_DIR": str(deep)}
        digest = hashlib.sha256(b":qa-long").hexdigest()[:16]
        endpoint = deep / "ooonana" / f"panel-{digest}.sock"
        assert len(os.fsencode(endpoint)) >= 108
        first = subprocess.Popen([sys.executable, "-B", str(SUPERVISOR)], env=long_env)
        wait(lambda: len(started(":qa-long", "ooonana-dock")) == 1, "Long runtime path failed")
        assert endpoint.is_socket() and endpoint.stat().st_mode & 0o777 == 0o600
        subprocess.run([sys.executable, "-B", str(SUPERVISOR), "--panel-only"],
                       env=long_env, check=True, timeout=5)
        wait(lambda: len(started(":qa-long", "ooonana-dock")) == 2, "Long path reload failed")
        stop(first)
        assert not endpoint.exists() and unrelated.poll() is None
    finally:
        for process in (first, second, unrelated):
            stop(process)

    # Exercise actual control-lock main with inert GTK/Manager replacements.
    control_source = ROOT / "packages/ooonana/usr/lib/ooonana/ui/window_controls.py"
    lock_probe = '''
import ast, fcntl, hashlib, os, signal, sys
from pathlib import Path
from types import SimpleNamespace
source, proof = map(Path, sys.argv[1:])
function = next(node for node in ast.parse(source.read_text()).body if isinstance(node, ast.FunctionDef) and node.name == "main")
namespace = dict(fcntl=fcntl, hashlib=hashlib, os=os, Path=Path, signal=signal,
                 Manager=lambda: proof.write_text("ready"),
                 Gtk=SimpleNamespace(main=signal.pause, main_quit=lambda: None),
                 GLib=SimpleNamespace(PRIORITY_DEFAULT=0, unix_signal_add=lambda *_: None))
sys.modules["gi"] = None  # Exercise the legacy GLib fallback in this isolated probe.
exec(compile(ast.Module(body=[function], type_ignores=[]), str(source), "exec"), namespace)
raise SystemExit(namespace["main"]())
'''
    first = second = None
    try:
        first = subprocess.Popen([sys.executable, "-B", "-c", lock_probe, str(control_source), str(fixture / "first")], env=first_env)
        second = subprocess.Popen([sys.executable, "-B", "-c", lock_probe, str(control_source), str(fixture / "second")], env=second_env)
        wait(lambda: (fixture / "first").exists() and (fixture / "second").exists(), "Controls blocked across displays")
        subprocess.run([sys.executable, "-B", "-c", lock_probe, str(control_source), str(fixture / "duplicate")], env=first_env, check=True, timeout=5)
        assert not (fixture / "duplicate").exists()
    finally:
        stop(first)
        stop(second)

    # Native GTK dock stays alive through both panel-only and i3 reloads.
    native_stub = binary / "ooonana-dock"
    native_stub.write_text(stub.read_text().replace("bar=sys.argv[-1]", 'bar="native-dock"'))
    native_stub.chmod(0o755)
    native_env = {**environment, "DISPLAY": ":qa-native"}
    native_runner = '''
import importlib.util, os, sys
spec = importlib.util.spec_from_file_location("panel_fixture", sys.argv[1])
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
module.native_dock_available = lambda: True
real_popen = module.subprocess.Popen
launches = [0]
def launch(command, *args, **kwargs):
    if command == ["ooonana-dock"]:
        launches[0] += 1
        if os.environ.get("FIXTURE_SPAWN_FAIL") and launches[0] == 2:
            raise OSError("disposable spawn failure")
    return real_popen(command, *args, **kwargs)
module.subprocess.Popen = launch
sys.argv = [sys.argv[1]]
raise SystemExit(module.main())
'''
    first = None
    try:
        first = subprocess.Popen([sys.executable, "-B", "-c", native_runner, str(SUPERVISOR)], env=native_env)
        wait(lambda: len(started(":qa-native", "native-dock")) == 1, "Native dock missing")
        for index, arguments in enumerate((["--panel-only"], []), 2):
            subprocess.run([sys.executable, "-B", str(SUPERVISOR), *arguments], env=native_env, check=True, timeout=5)
            wait(lambda: len(started(":qa-native", "ooonana")) == index, "Native panel reload failed")
        assert len(started(":qa-native", "native-dock")) == 1
        native_pid = started(":qa-native", "native-dock")[0]["pid"]
        os.kill(native_pid, 9)  # Only the disposable supervisor's owned child.
        wait(lambda: len(started(":qa-native", "native-dock")) == 2, "Crashed dock never recovered")
        assert len(started(":qa-native", "ooonana")) == 3, "Dock recovery restarted healthy panel"
        panel_pid = started(":qa-native", "ooonana")[-1]["pid"]
        os.kill(panel_pid, 9)
        wait(lambda: len(started(":qa-native", "ooonana")) == 4, "Crashed panel never recovered")
        assert len(started(":qa-native", "native-dock")) == 2, "Panel recovery restarted healthy dock"
        for count in (3, 4):
            os.kill(started(":qa-native", "native-dock")[-1]["pid"], 9)
            wait(lambda: len(started(":qa-native", "native-dock")) == count, "Dock retry failed")
        os.kill(started(":qa-native", "native-dock")[-1]["pid"], 9)
        time.sleep(1.2)
        assert first.poll() is None, "Persistent dock failure killed healthy panel session"
        assert len(started(":qa-native", "native-dock")) == 4, "Persistent crash caused unbounded restart loop"
        assert len(started(":qa-native", "ooonana")) == 4
        panel_pid = started(":qa-native", "ooonana")[-1]["pid"]
        stop(first)
        assert any(row["event"] == "stop" and row["pid"] == panel_pid for row in records())
    finally:
        stop(first)

    # Transient exec failure must not terminate a healthy sibling either.
    first = None
    retry_env = {**native_env, "DISPLAY": ":qa-spawn-error", "FIXTURE_SPAWN_FAIL": "1"}
    try:
        first = subprocess.Popen([sys.executable, "-B", "-c", native_runner, str(SUPERVISOR)], env=retry_env)
        wait(lambda: len(started(":qa-spawn-error", "native-dock")) == 1, "Spawn fixture missing")
        os.kill(started(":qa-spawn-error", "native-dock")[0]["pid"], 9)
        wait(lambda: len(started(":qa-spawn-error", "native-dock")) == 2, "Transient spawn failure was fatal")
        assert first.poll() is None and len(started(":qa-spawn-error", "ooonana")) == 1
    finally:
        stop(first)

    # Actual GIO is present in GUI QA; headless/minimal CI retains manual reload.
    watch, context = palette.watch_appearance(lambda: None)
    if watch is not None:
        watch.close()
        first = None
        theme_env = {**native_env, "DISPLAY": ":qa-live-theme"}
        preference = fixture / "config/ooonana/theme"
        preference.parent.mkdir(parents=True)
        preference.write_text("dark\n")
        try:
            first = subprocess.Popen([sys.executable, "-B", "-c", native_runner, str(SUPERVISOR)], env=theme_env)
            wait(lambda: len(started(":qa-live-theme", "ooonana")) == 1 and len(started(":qa-live-theme", "native-dock")) == 1,
                 "Live theme panel/dock missing")
            native_pid = started(":qa-live-theme", "native-dock")[0]["pid"]
            for index, theme, color in ((2, "light", "#ffffff"), (3, "dark", "#1b1f26")):
                replacement = preference.with_suffix(".next")
                replacement.write_text(theme + "\n"); replacement.replace(preference)
                wait(lambda: len(started(":qa-live-theme", "ooonana")) == index, "Atomic live palette refresh missing")
                assert started(":qa-live-theme", "ooonana")[-1]["background"] == color
                assert len(started(":qa-live-theme", "native-dock")) == 1
                assert not any(row["event"] == "stop" and row["pid"] == native_pid for row in records())
            print("ok actual GIO panel palette refresh preserves native dock")
        finally:
            stop(first)

    # Actual generated Wi-Fi status must not publish executable Polybar tags.
    status = builder.split('"$ROOTFS/usr/bin/ooonana-wifi-status" <<\'EOF\'\n', 1)[1].split('\nEOF', 1)[0]
    status = status.replace("PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin\n", "")
    status_script = fixture / "wifi-status"
    status_script.write_text(status)
    nmcli = binary / "nmcli"
    nmcli.write_text(f"#!{sys.executable}\n" + '''
import sys
print("enabled" if sys.argv[-1] == "radio" else "802-11-wireless:network%{F#ff0000}tag\\x01name")
''')
    nmcli.chmod(0o755)
    wifi_env = {**environment, "PATH": str(binary) + ":" + os.environ["PATH"]}
    wifi_env.pop("WSL_DISTRO_NAME", None)
    output = subprocess.check_output(["sh", str(status_script)], env=wifi_env, text=True, timeout=5)
    assert "%" not in output and "\x01" not in output and "network" in output, output

    # Track truncation must count Unicode characters, not slice UTF-8 bytes.
    mpc = binary / "mpc"
    title = "한글%노래🎵" * 10
    mpc.write_text(f"#!{sys.executable}\nimport sys\nprint('[playing]' if sys.argv[-1] == 'status' else {title!r})\n")
    mpc.chmod(0o755)
    output = subprocess.check_output(["sh", str(ROOT / "packages/ooonana/usr/bin/ooonana-media-status"), "--once"],
                                     env={**wifi_env, "OOONANA_MEDIA_MAX_CHARS": "14"}, text=True, timeout=5)
    assert output.partition(" ")[2].strip() == title.replace("%", "")[:14], output

    # Minimal shell fallback obeys same overflow bound without shell octal or
    # oversized arithmetic. No real notification daemon/session contacted.
    notification_source = (ROOT / "packages/ooonana/usr/bin/ooonana-notification-status").read_text()
    fallback = fixture / "notification-fallback"
    fallback.write_text("#!/bin/sh\nset -eu\nif ! command -v dunstctl" + notification_source.split("if ! command -v dunstctl", 1)[1])
    dunstctl = binary / "dunstctl"
    dunstctl.write_text(f"#!{sys.executable}\nimport os,sys\nprint('false' if sys.argv[1]=='is-paused' else os.environ['FIXTURE_COUNT'])\n")
    dunstctl.chmod(0o755)
    for count, suffix in (("0", "%{T-}"), ("0008", " 24"), ("999", " 999+"), ("9" * 10000, " 999+")):
        output = subprocess.check_output(["sh", str(fallback)], env={**wifi_env, "FIXTURE_COUNT": count}, text=True, timeout=5)
        assert output.strip().endswith(suffix), output

check_status_watchers()
print("ok panel session: reload scoped, unrelated bars preserved, children stopped, controls per display")
