"""Small, user-owned desktop presentation preferences."""

import json
import os
from pathlib import Path
import tempfile

IDLE_LOCK_MINUTES = (0, 1, 5, 10, 15, 30)
THEMES = {"glass": "Glass", "dark": "Graphite", "light": "Paper"}
DEFAULT_THEME = "glass"
GLASS_BLUR = {"off": "Off", "low": "Low", "balanced": "Balanced", "strong": "Strong"}
DEFAULTS = {"reduce_motion": False, "remember_notifications": False, "idle_lock_minutes": 0,
            "glass_blur": "balanced"}


def config_path():
    return Path(os.environ.get("XDG_CONFIG_HOME", str(Path.home() / ".config"))) / "ooonana" / "ui.json"


def resolved_theme():
    """Saved appearance wins over automatic session exports, not explicit pins."""
    override = os.environ.get("OOONANA_THEME_OVERRIDE")
    if override in THEMES:
        return override
    requested = os.environ.get("OOONANA_THEME")
    if requested in THEMES and requested != os.environ.get("OOONANA_THEME_INHERITED"):
        return requested
    for path in (config_path().with_name("theme"), Path("/etc/ooonana/theme")):
        try:
            with path.open("rb") as stream:
                saved = stream.readline(16).decode("ascii").rstrip("\n")
            if saved in THEMES:
                return saved
        except (OSError, UnicodeError):
            pass
    return requested if requested in THEMES else None


def refresh_gtk_theme():
    """Refresh owned GTK selection before toolkit initialization; retain custom themes."""
    selected = resolved_theme()
    if selected and os.environ.get("GTK_THEME", "") in (
        "", "Adwaita", "Adwaita:dark", "Adwaita-dark", "OoonanaGraphite", "OoonanaPaper", "OoonanaGlass"
    ):
        os.environ["GTK_THEME"] = "Adwaita" + ("" if selected == "light" else ":dark")
        return selected
    return None


def read_json(path, fallback, limit=1_000_000):
    try:
        with path.open("r", encoding="utf-8") as stream:
            text = stream.read(limit + 1)
        if len(text) > limit:
            return fallback
        return json.loads(text)
    except (OSError, ValueError, TypeError, RecursionError):
        return fallback


def write_json(path, value):
    if read_json(path, None) == value:
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    descriptor, temporary = tempfile.mkstemp(prefix=path.name + ".", dir=path.parent)
    try:
        with os.fdopen(descriptor, "w", encoding="utf-8") as output:
            json.dump(value, output, ensure_ascii=False)
            output.write("\n")
            output.flush()
            os.fsync(output.fileno())
        os.replace(temporary, path)
    finally:
        Path(temporary).unlink(missing_ok=True)


def load_preferences():
    data = read_json(config_path(), {}, limit=4096)
    return {key: data.get(key) if isinstance(data, dict) and valid_preference(key, data.get(key)) else default
            for key, default in DEFAULTS.items()}


def valid_preference(key, value):
    if key == "glass_blur":
        return isinstance(value, str) and value in GLASS_BLUR
    return (type(value) is int and value in IDLE_LOCK_MINUTES if key == "idle_lock_minutes" else
            key in DEFAULTS and isinstance(value, bool))


def save_preferences(**changes):
    data = load_preferences()
    data.update({key: value for key, value in changes.items() if key in DEFAULTS and valid_preference(key, value)})
    write_json(config_path(), data)
    return data


def transition_ms():
    return 0 if load_preferences()["reduce_motion"] else 180
