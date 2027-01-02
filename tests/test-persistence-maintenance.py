#!/usr/bin/env python3
"""Fresh directory fixtures only; never mount, signal services or open host disks."""
import ast
import errno
import hashlib
import importlib.util
import os
from pathlib import Path
import shutil
import stat
import subprocess
import sys
import tempfile
from types import SimpleNamespace
from unittest.mock import patch

root = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(root / "packages/ooonana/usr/lib/ooonana"))
import persistence as storage
from storage_health import storage_health


def reject(operation, *args):
    try:
        operation(*args)
    except (OSError, ValueError):
        return
    raise AssertionError("Unsafe operation accepted")


with tempfile.TemporaryDirectory(dir="/dev/shm", prefix="ooonana-source-") as temporary, tempfile.TemporaryDirectory(prefix="ooonana-backup-") as backup_temp:
    mount = Path(temporary)
    upper = mount / "overlay/upper"
    (upper / "home/user").mkdir(parents=True)
    (mount / "overlay/work").mkdir()
    (mount / "overlay/base-id").write_text("old-base\n")
    (upper / "home/user/notes").write_text("saved user data")
    (upper / "etc").mkdir()
    (upper / "etc/old-service").write_text("must not mask new base")
    os.link(upper / "home/user/notes", upper / "home/user/linked")
    os.symlink("/outside/not-read", upper / "home/user/link")
    supports_xattrs = True
    try:
        os.setxattr(upper / "home/user/notes", "user.fixture", b"preserve xattrs")
    except OSError as error:
        if error.errno not in (errno.ENOTSUP, errno.EOPNOTSUPP):
            raise
        supports_xattrs = False
        print("SKIP user-xattr assertion: runner tmpfs lacks user extended attributes; all other checks remain active")
    os.mkfifo(upper / "offline-fifo")
    snapshot = storage.tree_entries(upper)
    output = Path(backup_temp) / "verified"
    # An I/O fault on every directory scan must never look like an empty home.
    scan = os.scandir
    def unreadable_home(path):
        if not isinstance(path, int) and Path(path) == upper / "home/user":
            raise OSError(errno.EIO, "fixture directory read failed")
        return scan(path)
    with patch.object(os, "scandir", unreadable_home):
        reject(storage.export_backup, mount, "abcd-1234", output)
    assert not output.exists() and storage.tree_entries(upper) == snapshot
    backup = storage.export_backup(mount, "abcd-1234", output)
    assert storage.tree_entries(backup / "upper") == snapshot
    manifest = backup / "manifest.json"
    manifest_data = manifest.read_bytes()
    manifest.write_text("[]")
    reject(storage.migrate, mount, "abcd-1234", "new-base", backup)
    manifest.unlink()
    other = backup / "other"
    other.write_bytes(manifest_data)
    manifest.symlink_to(other)
    reject(storage.migrate, mount, "abcd-1234", "new-base", backup)
    manifest.unlink()
    other.rename(manifest)
    local_backup = mount / "same-volume"
    local_backup.mkdir()
    (local_backup / "manifest.json").write_bytes(manifest_data)
    storage.copy_tree(upper, local_backup / "upper", snapshot)
    assert storage.tree_entries(local_backup / "upper") == snapshot
    with patch.object(storage, "check_space", lambda *_: None):
        reject(storage.migrate, mount, "abcd-1234", "new-base", local_backup)
    assert (backup / "upper/home/user/notes").stat().st_ino == (backup / "upper/home/user/linked").stat().st_ino
    # Identical bytes/metadata do not prove a hardlink relationship survived.
    linked = backup / "upper/home/user/linked"
    parent_entry = next(item for item in snapshot if item["path"] == "home/user")
    linked.unlink()
    shutil.copy2(backup / "upper/home/user/notes", linked)
    os.utime(linked.parent, ns=(parent_entry["mtime_ns"], parent_entry["mtime_ns"]))
    reject(storage.migrate, mount, "abcd-1234", "new-base", backup)
    linked.unlink()
    os.link(backup / "upper/home/user/notes", linked)
    os.utime(linked.parent, ns=(parent_entry["mtime_ns"], parent_entry["mtime_ns"]))
    assert storage.tree_entries(backup / "upper") == snapshot
    reject(storage.export_backup, mount, "abcd-1234", output)
    reject(storage.offline_mount, mount, "abcd-1234")  # Not mounted ext4; never accepts arbitrary dirs.
    reject(storage.real_directory, Path("/"))
    os.symlink(upper, mount / "unsafe")
    reject(storage.real_directory, mount / "unsafe")
    (upper / "home/user/notes").write_text("changed after backup")
    reject(storage.migrate, mount, "abcd-1234", "new-base", backup)
    (upper / "home/user/notes").write_text("saved user data")
    # Restore exact saved metadata to model offline, unchanged backup source.
    entry = next(item for item in snapshot if item["path"] == "home/user/notes")
    os.utime(upper / entry["path"], ns=(entry["mtime_ns"], entry["mtime_ns"]))
    actual_copy = storage.copy_tree
    def concurrent_change(source, target, entries, data_only=False):
        actual_copy(source, target, entries, data_only)
        (upper / "etc/old-service").write_text("changed during copy")
    with patch.object(storage, "check_space", lambda *_: None), patch.object(storage, "copy_tree", concurrent_change):
        reject(storage.migrate, mount, "abcd-1234", "new-base", backup)
    assert (mount / "overlay/base-id").read_text() == "old-base\n"
    assert (upper / "etc/old-service").read_text() == "changed during copy"
    service = next(item for item in snapshot if item["path"] == "etc/old-service")
    (upper / service["path"]).write_text("must not mask new base")
    os.utime(upper / service["path"], ns=(service["mtime_ns"], service["mtime_ns"]))
    assert storage.tree_entries(upper) == snapshot
    def damaged_copy(source, target, entries, data_only=False):
        actual_copy(source, target, entries, data_only)
        (target / "user/notes").write_text("corrupt fixture copy")
    with patch.object(storage, "check_space", lambda *_: None), patch.object(storage, "copy_tree", damaged_copy):
        reject(storage.migrate, mount, "abcd-1234", "new-base", backup)
    assert (mount / "overlay/base-id").read_text() == "old-base\n"
    assert storage.tree_entries(upper) == snapshot
    with patch.object(storage, "check_space", lambda *_: None):
        previous = storage.migrate(mount, "abcd-1234", "new-base", backup)
    assert previous.is_dir() and storage.tree_entries(previous / "upper") == snapshot
    assert (upper / "home/user/notes").read_text() == "saved user data"
    assert not (upper / "etc").exists()
    assert (mount / "overlay/base-id").read_text() == "new-base\n"
    assert os.readlink(upper / "home/user/link") == "/outside/not-read"
    if supports_xattrs:
        assert os.getxattr(upper / "home/user/notes", "user.fixture") == b"preserve xattrs"
    # Exercise musl's syscall-only API on glibc hosts too.
    actual_libc = storage.ctypes.CDLL(None, use_errno=True)
    with patch.object(storage.ctypes, "CDLL", lambda *_args, **_kwargs: SimpleNamespace(syscall=actual_libc.syscall)):
        old = mount / "syscall-old"
        new = mount / "syscall-new"
        old.mkdir()
        (old / "identity").write_text("old")
        storage.atomic_rename(old, new, 1)
        assert not old.exists() and (new / "identity").read_text() == "old"
        old.mkdir()
        (old / "identity").write_text("new")
        storage.atomic_rename(old, new, 2)
        assert (old / "identity").read_text() == "old" and (new / "identity").read_text() == "new"
        reject(storage.atomic_rename, old, new, 1)
        with patch.object(storage.platform, "machine", lambda: "unknown-abi"):
            reject(storage.atomic_rename, old, new, 2)
    occupied = mount / "occupied"
    occupied.mkdir()
    reject(storage.atomic_rename, previous, occupied, 1)
    assert previous.is_dir() and occupied.is_dir()
    with patch.object(storage.shutil, "disk_usage", lambda _: SimpleNamespace(free=1)):
        reject(storage.check_space, mount, snapshot)

with tempfile.TemporaryDirectory() as temporary:
    metadata = Path(temporary)
    assert storage_health(metadata)["mode"] == "installed"
    (metadata / "persistence-mode").write_text("usb")
    values = dict(f_bavail=1000000, f_frsize=4096, f_blocks=2000000, f_files=10000, f_favail=9000, f_flag=0)
    check = lambda _: SimpleNamespace(**values)
    assert storage_health(metadata, statvfs=check)["level"] == "ok"
    values["f_bavail"] = 20000
    assert storage_health(metadata, statvfs=check)["level"] == "low"
    values["f_bavail"] = 1000
    assert storage_health(metadata, statvfs=check)["level"] == "critical"
    values["f_bavail"] = 1000000
    values["f_flag"] = os.ST_RDONLY
    assert storage_health(metadata, statvfs=check)["readonly"]
    values["f_flag"], values["f_favail"] = 0, 0
    assert storage_health(metadata, statvfs=check)["level"] == "critical"

# Geometry logic without importing GTK or touching display.
source = (root / "packages/ooonana/usr/lib/ooonana/ui/window_controls.py").read_text()
function = next(node for node in ast.parse(source).body if isinstance(node, ast.FunctionDef) and node.name == "decoration_targets")
namespace = {"WIDTH": 88}
exec(compile(ast.Module(body=[function], type_ignores=[]), "geometry-fixture", "exec"), namespace)
targets = namespace["decoration_targets"]
def client(identifier, **extra):
    return dict(id=identifier, window=identifier, rect=dict(x=-1200, y=40),
                deco_rect=dict(x=0, y=0, width=500, height=24), **extra)
first, second = client(1), client(2)
tree = dict(nodes=[dict(type="workspace", name="1", nodes=[dict(layout="tabbed", focus=[2, 1], nodes=[first, second])])])
assert set(targets(tree, {"1"})) == {2}
second["fullscreen_mode"] = 1
assert targets(tree, {"1"}) == {}
second["fullscreen_mode"] = 0
assert targets(tree, {"2"}) == {}
assert targets(tree, {"1"})[2] == (-788, 40, 24)
workspace = tree["nodes"][0]
workspace["fullscreen_mode"] = 1  # Normal i3 workspace, not client fullscreen.
assert set(targets(tree, {"1"})) == {2}
workspace["nodes"] = []
workspace["floating_nodes"] = [dict(id=10, rect=dict(x=-1200, y=40, width=500, height=330), nodes=[first]),
                                dict(id=20, rect=dict(x=-1200, y=40, width=500, height=330), nodes=[second])]
workspace["focus"] = [20, 10]
assert set(targets(tree, {"1"})) == {2}
workspace["focus"] = [10, 20]
assert set(targets(tree, {"1"})) == {1}
second["fullscreen_mode"] = 2
tree["nodes"].append(dict(type="workspace", name="2", nodes=[client(3)]))
assert targets(tree, {"1", "2"}) == {}

# Upgrade default action only; never downgrade installed getty or custom hooks.
source = (root / "scripts/build-ooonana-core-package.sh").read_text()
hook = source.split('cat >"$OUT_DIR/hooks/$runtime_id.healthcheck" <<\'CHECK\'\n', 1)[1].split('\nCHECK', 1)[0]
with tempfile.TemporaryDirectory() as temporary:
    prefix = Path(temporary)
    (prefix / "usr/bin").mkdir(parents=True)
    (prefix / "etc").mkdir()
    (prefix / "var/tmp").mkdir(parents=True)
    (prefix / "var/tmp").chmod(0o1777)
    for helper in ("ooonana", "ooonana-setup", "ooonana-memory", "ooonana-panel-start", "ooonana-xsettings",
                   "ooonana-lock", "ooonana-session", "ooonana-session-services", "ooonana-session-guard", "ooonana-input-method", "ooonana-tray", "ooonana-controls", "ooonana-shell", "ooonana-window-list", "ooonana-shutdown-cleanup",
                   "ooonana-live-console", "ooonana-storage-watch", "ooonana-persistence", "start-ooonana-i3",
                   "ooonana-i3-session", "gzip", "gdbus"):
        path = prefix / "usr/bin" / helper
        path.write_text('#!/bin/sh\necho "ooonana 0.9.9"\n')
        path.chmod(0o755)
    assets = (
        "usr/lib/ooonana/ui/setup_app.py",
        "usr/lib/ooonana/xsettings_session.py", "usr/lib/ooonana/legacy_gtk_style.py",
        "usr/lib/ooonana/lock_screen.py", "usr/lib/ooonana/lock_readiness.py",
        "usr/lib/ooonana/desktop_launch.py",
        "usr/lib/ooonana/session_control.py",
        "usr/lib/ooonana/session_services.py", "etc/elogind/logind.conf.d/90-ooonana.conf",
        "usr/lib/ooonana/input_method.py", "usr/share/ooonana/input-method-profile",
        "usr/lib/ooonana/tray_model.py", "usr/lib/ooonana/tray_service.py", "usr/lib/ooonana/legacy_tray.py",
        "usr/lib/ooonana/ui/tray_app.py", "usr/lib/ooonana/ui/glass_blur.py", "etc/ooonana/picom-wsl-default.conf",
        "usr/share/themes/OoonanaGraphite/gtk-3.0/gtk.css",
        "usr/share/themes/OoonanaGlass/gtk-3.0/gtk.css", "usr/share/themes/OoonanaGlass/gtk-3.0/gtk-dark.css",
        "usr/lib/ooonana/ui/shell_flyout.py", "usr/lib/ooonana/ui/shell_pointer.py", "usr/lib/ooonana/ui/shell_client.py",
        "usr/share/themes/OoonanaPaper/gtk-3.0/gtk.css", "usr/share/themes/Ooonana/gtk-3.0/common.css",
    )
    for asset in assets:
        target = prefix / asset
        target.parent.mkdir(parents=True, exist_ok=True)
        if asset == "etc/ooonana/picom-wsl-default.conf":
            # The package build generates this policy from picom.conf.
            target.write_text("use-damage = false;\n")
        else:
            shutil.copyfile(root / "packages/ooonana" / asset, target)
    environment = {**os.environ, "OOONANA_ROOT": str(prefix), "OOONANA_PKG_VERSION": "0.9.9"}

    def check_healthcheck(error=None):
        result = subprocess.run(["sh"], input=hook, text=True, env=environment, capture_output=True)
        if error is None:
            assert result.returncode == 0, (result.stdout, result.stderr)
            assert "OOONANA_CORE_HEALTHCHECK_OK" in result.stdout
            assert "missing ]" not in result.stderr, result.stderr
        else:
            assert result.returncode != 0 and error in result.stderr, (result.stdout, result.stderr)
            assert "OOONANA_CORE_HEALTHCHECK_OK" not in result.stdout

    check_healthcheck()
    # Keep production guards strict: absent/non-executable helpers and absent/
    # empty assets must still fail. Only this disposable fixture changed.
    for helper in ("ooonana-setup", "ooonana-xsettings", "ooonana-lock", "ooonana-tray", "ooonana-controls",
                   "start-ooonana-i3", "ooonana-i3-session", "ooonana-live-console"):
        path = prefix / "usr/bin" / helper
        missing = "core healthcheck: missing " + ("setup command" if helper == "ooonana-setup" else helper)
        saved = path.read_bytes()
        path.unlink()
        check_healthcheck(missing)
        path.write_bytes(saved)
        path.chmod(0o644)
        check_healthcheck(missing)
        path.chmod(0o755)
    for asset in assets:
        path = prefix / asset
        saved = path.read_bytes()
        path.unlink()
        check_healthcheck("core healthcheck: missing " + asset)
        path.write_bytes(b"")
        check_healthcheck("core healthcheck: missing " + asset)
        path.write_bytes(saved)
    check_healthcheck()
    (prefix / "etc/init.d").mkdir()
    rcs = prefix / "etc/init.d/rcS"
    old = "factory boot script\n"
    new = ": >/run/ooonana/desktop-pending\n"
    hook = hook.replace("b4f769290f9ca6b50d74d05b725ce1101ea941e76f035e6907970ebd569d2d34",
                        hashlib.sha256(old.encode()).hexdigest())
    hook = hook.replace("@RCS_SHA@", hashlib.sha256(new.encode()).hexdigest())
    proposed = rcs.with_name("rcS.ooonana-new")
    inittab = prefix / "etc/inittab"
    legacy = "::sysinit:/etc/init.d/rcS\ntty1::respawn:/bin/sh -l\nttyS0::respawn:/bin/sh\n"
    inittab.write_text(legacy)
    rcs.write_text("local changes\n")
    proposed.write_text(new)
    check_healthcheck()
    assert rcs.read_text() == "local changes\n" and inittab.read_text() == legacy
    rcs.write_text(old)
    proposed.write_text("different file\n")
    check_healthcheck()
    assert rcs.read_text() == old and inittab.read_text() == legacy
    proposed.write_text(new)
    check_healthcheck()
    assert rcs.read_text() == new
    assert "tty1::respawn:/usr/bin/ooonana-live-console" in inittab.read_text()
    migrated = inittab.read_text()
    assert "::once:/usr/bin/ooonana-live-console --serial" in migrated and "ttyS0:" not in migrated
    current = legacy.replace("/bin/sh -l", "/usr/bin/ooonana-live-console")
    inittab.write_text(current)
    check_healthcheck()
    check_healthcheck()
    assert inittab.read_text() == migrated
    custom_serial = current.replace("ttyS0::respawn:/bin/sh", "ttyS0::respawn:/custom")
    inittab.write_text(custom_serial)
    check_healthcheck()
    assert inittab.read_text() == custom_serial
    custom = legacy + "tty1::once:/custom\n"
    inittab.write_text(custom)
    check_healthcheck()
    assert inittab.read_text() == custom
    auth = "tty1::respawn:/bin/busybox getty 38400 tty1\n"
    for shutdown, changed in (("::shutdown:/bin/umount -a -r\n", True),
                              ("::shutdown:/custom/shutdown\n", False),
                              ("::shutdown:/bin/umount -a -r\n::shutdown:/custom/hook\n", False)):
        inittab = prefix / "etc/inittab"
        inittab.write_text(auth + shutdown)
        check_healthcheck()
        assert inittab.read_text().startswith(auth)
        assert ("ooonana-shutdown-cleanup --from-init" in inittab.read_text()) == changed

bunana = (root / "packages/ooonana/usr/bin/bunana").read_text()
normal = bunana.split('if [ "$force" = 1 ]; then', 1)[1].split("\nfi\n", 1)[1]
assert "poweroff -f" not in normal and "reboot -f" not in normal
assert "reboot -f" not in (root / "packages/ooonana/etc/profile.d/ooonana-shell.sh").read_text()
assert "--from-init" in (root / "scripts/build-scratch-rootfs.sh").read_text()
cleanup = (root / "packages/ooonana/usr/bin/ooonana-shutdown-cleanup").read_text()
context = cleanup.split("shutdown_context_allowed() {\n", 1)[1].split("\n}", 1)[0]
predicate = "shutdown_context_allowed() {\n" + context + '\n}\nshutdown_context_allowed "$@"'
for parent, executable, command, hook, allowed in (
        ("1", "/bin/busybox", "/bin/busybox init ", "yes", True),
        ("1", "/bin/busybox", "/sbin/init ", "yes", True),
        ("1", "/bin/busybox", "init ", "yes", True),
        ("1", "/mnt/ooonana-shutdown/bin/busybox", "init ", "yes", True),
        ("1", "/mnt/ooonana-shutdown/lib/ld-musl-x86_64.so.1", "init ", "yes", True),
        ("1", "/mnt/ooonana-shutdown/lib/ld-musl-x86_64.so.1", "/bin/sh ", "yes", False),
        ("1", "/usr/lib/ld-musl-x86_64.so.1", "init ", "yes", False),
        ("1", "/bin/busybox", "/bin/sh ", "yes", False),
        ("1", "/bin/busybox", "/bin/busybox sh ", "yes", False),
        ("1", "/bin/busybox", "init ", "no", False),
        ("2", "/bin/busybox", "init ", "yes", False)):
    result = subprocess.run(["sh", "-c", predicate, "fixture", parent, executable, command, hook])
    assert (result.returncode == 0) == allowed
ram_cleanup = (root / "scripts/lib/live-shutdown.sh").read_text()
steps = ("pivot_root . oldroot", "release_mount /oldroot", "release_mount /persist",
         "losetup -d /dev/loop1", "mount -o remount,ro /iso", "release_mount /iso")
assert [ram_cleanup.index(step) for step in steps] == sorted(ram_cleanup.index(step) for step in steps)
assert "umount -l" not in ram_cleanup and "umount -f" not in ram_cleanup
assert "OOONANA_SHUTDOWN_CLEANUP_FAILED" in ram_cleanup
release = ram_cleanup.split("release_mount() {\n", 1)[1].split("\n}\n", 1)[0]
mount_fixture = """
calls=0
umount() {
  [ "$#" = 1 ] && [ "$1" = /oldroot ] || exit 77
  calls=$((calls + 1))
  [ "$calls" -ge "$succeeds_on" ]
}
sleep() { :; }
"""
for succeeds_on, expected, calls in ((1, 0, 1), (3, 0, 3), (6, 1, 5)):
    result = subprocess.run(
        ["sh", "-c", f"succeeds_on={succeeds_on}\n{mount_fixture}\nrelease_mount() {{\n{release}\n}}\n"
         'release_mount /oldroot; rc=$?; echo "$calls"; exit "$rc"'],
        capture_output=True, text=True, timeout=5,
    )
    assert result.returncode == expected and int(result.stdout) == calls
    assert ("OOONANA_SHUTDOWN_UNMOUNT_FAILED: /oldroot" in result.stderr) == bool(expected)
# Two closed rescue children must leave PID1's shutdown action running.
hold = ram_cleanup.split("shutdown_failed() {\n", 1)[1].split("\n}\n", 1)[0]
assert "exec " not in "\n".join(line for line in hold.splitlines() if not line.lstrip().startswith("#"))
with tempfile.TemporaryDirectory() as temporary:
    fixture = Path(temporary)
    script = fixture / "hold.sh"
    script.write_text("""#!/bin/sh
set -eu
rescue_count=0
sleep() { :; }
ooonana_rescue_child() {
  rescue_count=$((rescue_count + 1))
  echo "RESCUE_CHILD:$rescue_count"
  [ "$rescue_count" -lt 3 ] || exit 73
  return 1
}
shutdown_failed() {
""" + hold.replace("[ -x /mnt/ooonana-shutdown/lib/ld-musl-x86_64.so.1 ]", "true").replace(
    "/mnt/ooonana-shutdown/lib/ld-musl-x86_64.so.1 /mnt/ooonana-shutdown/bin/busybox sh", "ooonana_rescue_child") + "\n}\nshutdown_failed 1\necho UNSAFE_SHUTDOWN_RETURN\n")
    result = subprocess.run(["sh", str(script)], capture_output=True, text=True, timeout=5)
    assert result.returncode == 73 and "RESCUE_CHILD:3" in result.stdout
    assert "UNSAFE_SHUTDOWN_RETURN" not in result.stdout
    assert result.stderr.count("OOONANA_SHUTDOWN_HELD") == 2
print("PERSISTENCE_MAINTENANCE_OK backup/xattrs/hardlinks/tamper/atomic-migration/space/geometry/shutdown-policy")
