#!/usr/bin/env python3
"""Exercise CPU profile selection and rollback with fake sysfs files."""
from pathlib import Path
import runpy
import tempfile
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
profile = runpy.run_path(str(ROOT / "packages/ooonana/usr/lib/ooonana/power_profile.py"))
apply_profile = profile["apply_profile"]


def policy(directory, driver, governor, governors, epp=None):
    directory.mkdir()
    (directory / "scaling_driver").write_text(driver)
    (directory / "scaling_governor").write_text(governor)
    (directory / "scaling_available_governors").write_text(governors)
    if epp:
        (directory / "energy_performance_preference").write_text(epp)
        (directory / "energy_performance_available_preferences").write_text(
            "default performance balance_performance balance_power power"
        )
    return directory


def value(directory, name):
    return (directory / name).read_text().strip()


with tempfile.TemporaryDirectory(prefix="ooonana-profile-test-") as temporary:
    root = Path(temporary)
    sysfs = root / "cpufreq"
    sysfs.mkdir()
    saved = root / "profile"
    intel = policy(sysfs / "policy0", "intel_pstate", "performance", "performance powersave", "performance")
    amd = policy(sysfs / "policy4", "amd-pstate-epp", "performance", "performance powersave", "performance")
    generic = policy(sysfs / "policy8", "acpi-cpufreq", "performance", "performance ondemand powersave")
    assert apply_profile(sysfs, "balanced", saved) == 3
    assert value(intel, "scaling_governor") == value(amd, "scaling_governor") == "powersave"
    assert value(intel, "energy_performance_preference") == value(amd, "energy_performance_preference") == "balance_performance"
    assert value(generic, "scaling_governor") == "ondemand"
    assert saved.read_text().strip() == "balanced"

    write = Path.write_text

    def reject_hint(path, data, *args, **kwargs):
        if path == amd / "energy_performance_preference" and data.strip() == "power":
            raise OSError("fixture rejects preference")
        return write(path, data, *args, **kwargs)

    with patch.object(Path, "write_text", reject_hint):
        try:
            apply_profile(sysfs, "battery-saver", saved)
        except OSError:
            pass
        else:
            raise AssertionError("Kernel refusal was hidden")
    assert value(intel, "energy_performance_preference") == "balance_performance"
    assert saved.read_text().strip() == "balanced"
    assert apply_profile(sysfs, "performance", saved) == 3
    assert value(intel, "scaling_governor") == value(amd, "scaling_governor") == value(generic, "scaling_governor") == "performance"
    assert saved.read_text().strip() == "performance"
    assert apply_profile(root / "absent", "battery-saver", saved) == 0
    assert saved.read_text().strip() == "performance"
print("ok power-profile: Intel and AMD hints, generic driver, rollback and absent sysfs")
