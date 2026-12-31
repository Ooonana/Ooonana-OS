#!/usr/bin/env python3
import ast
import os
from pathlib import Path
import stat
import sys
import tempfile

root = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(root / "packages/ooonana/usr/lib/ooonana/ui"))
from ui_preferences import config_path, load_preferences, save_preferences, transition_ms
from notification_utils import NotificationState
import glass_blur
import notification_utils

with tempfile.TemporaryDirectory() as directory:
    os.environ["XDG_CONFIG_HOME"] = directory + "/config"
    assert load_preferences() == {"reduce_motion": False, "remember_notifications": False,
                                  "idle_lock_minutes": 0, "glass_blur": "balanced"}
    save_preferences(glass_blur="low")
    for invalid in ("auto", 1, None, True, {}, []):
        save_preferences(glass_blur=invalid)
        assert load_preferences()["glass_blur"] == "low"
    assert transition_ms() == 180
    save_preferences(reduce_motion=True)
    assert transition_ms() == 0
    assert stat.S_IMODE(config_path().stat().st_mode) == 0o600
    save_preferences(remember_notifications=True)
    assert load_preferences()["remember_notifications"]
    save_preferences(idle_lock_minutes=10)
    assert load_preferences()["idle_lock_minutes"] == 10
    assert load_preferences()["glass_blur"] == "low"
    for invalid in (True, False, -1, 2, 3600, "10", None):
        save_preferences(idle_lock_minutes=invalid)
        assert load_preferences()["idle_lock_minutes"] == 10
    save_preferences(reduce_motion=False)
    assert load_preferences()["idle_lock_minutes"] == 10
    config_path().write_text('{"reduce_motion":"false"}')
    assert not load_preferences()["reduce_motion"]
    state = NotificationState(Path(directory) / "state")
    message = {"id": 3, "timestamp": 100, "app": "Test", "summary": "Ready", "body": "Plain text"}
    assert state.unread([message]) == 1
    state.mark_read([message])
    assert state.unread([message]) == 0
    changed = {**message, "timestamp": 101}
    assert state.unread([changed]) == 1
    assert state.merge([message], False) == [{**message, "archived": False}]
    assert not state.archive_path.exists()
    assert not state.merge([message], True)[0]["archived"]
    assert stat.S_IMODE(state.archive_path.stat().st_mode) == 0o600
    from unittest.mock import patch
    builder = (root / "scripts/build-full-i3-rootfs.sh").read_text()
    template = builder.split('''"$ROOTFS/etc/ooonana/picom.conf" <<'EOF'\n''', 1)[1].split("\nEOF", 1)[0] + "\n"
    source = Path(directory) / "picom.conf"
    source.write_text(template)
    previous = template.replace(glass_blur.kernel(7), glass_blur.kernel(13))
    assert glass_blur.render(previous, "balanced") == template
    with patch.dict(os.environ, DISPLAY=":92", XDG_RUNTIME_DIR=directory), \
            patch.dict(glass_blur.TEMPLATES, native=source):
        target = glass_blur.runtime_path()
        assert not glass_blur.refresh_blur("low")
        glass_blur.write_config("native", "balanced", target)
        assert target.read_text() == "# Ooonana Glass native\n" + template
        assert target.stat().st_mode & 0o777 == 0o600
        os.environ["DISPLAY"] = ":92.0"
        assert target == glass_blur.runtime_path()
        with patch("glass_blur.os.replace") as replace_config:
            assert glass_blur.refresh_blur("balanced")
            replace_config.assert_not_called()
        for level, taps in (("strong", 13), ("low", 3), ("off", 0), ("balanced", 7)):
            assert glass_blur.refresh_blur(level)
            actual = target.read_text()
            assert "use-damage = true;" in actual and "vsync = true;" in actual
            assert "opacity = 0.96;" in actual and "_OOONANA_GLASS_MOVING@" in actual
            if taps:
                assert glass_blur.kernel(taps) in actual and actual.count("blur-background = true;") == 2
            else:
                assert 'blur-method = "none";' in actual and "blur-kern" not in actual
                assert "blur-background = true;" not in actual
        assert source.read_text() == template
        os.environ["DISPLAY"] = ":93"
        assert target != glass_blur.runtime_path() and not glass_blur.refresh_blur("off")
        for edited in (template + '@include "local.conf"\n', template.replace('7,1,', '5,1,')):
            try:
                glass_blur.render(edited, "balanced")
            except ValueError:
                pass
            else:
                raise AssertionError("Custom compositor policy overwritten")
    with patch.object(notification_utils, "write_json", side_effect=PermissionError("owned fixture storage denied")) as writer:
        preview = state.snapshot([changed], True)
        assert len(preview) == 2 and not preview[0]["archived"] and preview[1]["archived"]
        writer.assert_not_called()
        try:
            state.merge([changed], True)
        except PermissionError:
            pass
        else:
            raise AssertionError("Archive write failure not reported")
        assert state.snapshot([changed], True) == preview
    assert state.merge([], True)[0]["archived"]
    state.forget(message)
    assert not state.merge([], True)
    state.merge([message], True)
    state.clear_saved()
    assert not state.archive_path.exists()
    os.environ["XDG_STATE_HOME"] = str(Path(directory) / "badge-state")
    original_history, original_run = notification_utils.read_history, notification_utils.subprocess.run
    notification_utils.read_history = lambda: (0, '[ [{"id":3,"timestamp":100,"appname":"Test","summary":"Ready","body":"Plain text"}] ]')
    from types import SimpleNamespace
    notification_utils.subprocess.run = lambda command, **_kwargs: SimpleNamespace(returncode=0, stdout="false" if command[1] == "is-paused" else "0")
    with patch.object(notification_utils, "read_queue_properties", return_value={}):
        assert notification_utils.notification_badge().endswith(" 1")
        notification_utils.NotificationState().mark_read([message])
        assert not notification_utils.notification_badge().endswith(" 1")
    notification_utils.read_history, notification_utils.subprocess.run = original_history, original_run

source = (root / "packages/ooonana/usr/lib/ooonana/ui/ai_app.py").read_text()
method = next(node for node in ast.parse(source).body if isinstance(node, ast.FunctionDef) and node.name == "offline_stage_labels")
namespace = {}
exec(compile(ast.Module(body=[method], type_ignores=[]), "offline-stages", "exec"), namespace)
stages = namespace["offline_stage_labels"](True, False, 0, False)
assert stages[0][1] == "Installed" and stages[1][1] == "Setup required"
assert stages[2][1] == "Download required" and stages[3][1] == "Stopped / unverified"
print("ok gui-preferences")
