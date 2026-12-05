#!/usr/bin/env python3
"""Select supported CPU frequency settings for an Ooonana power profile."""
import argparse
import fcntl
import os
from pathlib import Path
import platform
import sys
import tempfile


CPUFREQ = Path("/sys/devices/system/cpu/cpufreq")
CONFIG = Path("/etc/ooonana/power-profile")
PROFILES = ("battery-saver", "balanced", "performance")
EPP = "energy_performance_preference"
EPP_CHOICES = {
    "battery-saver": ("power", "balance_power"),
    "balanced": ("balance_performance", "balance_power"),
    "performance": ("performance",),
}


def read(path):
    try:
        return path.read_text().strip()
    except OSError:
        return ""


def saved_profile():
    value = read(CONFIG)
    return value if value in PROFILES else "balanced"


def profile_plan(sysfs, profile):
    plans = {}
    for policy in sorted(sysfs.glob("policy[0-9]*")):
        governors = read(policy / "scaling_available_governors").split()
        driver = read(policy / "scaling_driver")
        preferences = read(policy / "energy_performance_available_preferences").split()
        dynamic_pstate = driver in ("intel_pstate", "amd-pstate-epp")
        if profile == "performance":
            choices = ("performance",)
        elif dynamic_pstate:
            choices = ("powersave",)
        elif profile == "balanced":
            choices = ("schedutil", "ondemand")
        else:
            choices = ("conservative", "powersave")
        settings = {}
        governor = next((name for name in choices if name in governors), None)
        if governor and read(policy / "scaling_governor"):
            settings["scaling_governor"] = governor
        hint = next((name for name in EPP_CHOICES[profile] if name in preferences), None)
        if hint and read(policy / EPP):
            settings[EPP] = hint
        if settings:
            plans[policy] = settings
    return plans


def write_setting(path, value):
    if path.read_text().strip() != value:
        path.write_text(value + "\n")
    if path.read_text().strip() != value:
        raise OSError(f"{path.name} did not accept {value}")


def save_profile(destination, profile):
    with tempfile.NamedTemporaryFile(mode="w", dir=destination.parent, delete=False) as handle:
        temporary = Path(handle.name)
    try:
        temporary.write_text(profile + "\n")
        temporary.chmod(0o644)
        temporary.replace(destination)
    finally:
        temporary.unlink(missing_ok=True)


def apply_profile(sysfs, profile, destination=None):
    plans = profile_plan(sysfs, profile)
    attempted = []
    try:
        for policy, settings in plans.items():
            # Governor changes can reset EPP. Restore the governor first.
            originals = {}
            for name in ("scaling_governor", EPP):
                value = read(policy / name)
                if value:
                    originals[name] = value
            attempted.append((policy, originals))
            for name, value in settings.items():
                write_setting(policy / name, value)
        if plans and destination is not None:
            save_profile(destination, profile)
    except OSError:
        for policy, originals in reversed(attempted):
            for name, value in originals.items():
                try:
                    write_setting(policy / name, value)
                except OSError as error:
                    print(f"CPU profile rollback for {policy.name}/{name} failed: {error}", file=sys.stderr)
        raise
    return len(plans)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("profile", nargs="?", choices=PROFILES)
    parser.add_argument("--restore", action="store_true", help="Apply saved profile at boot")
    parser.add_argument("--dry-run", action="store_true", help="Show settings without applying")
    args = parser.parse_args()
    if args.profile and args.restore:
        parser.error("specify a profile or --restore")

    if "microsoft" in platform.release().lower():
        print("CPU power profiles unavailable in WSL")
        return 0 if args.restore or args.dry_run or not args.profile else 1
    if args.dry_run or (not args.profile and not args.restore):
        profile = args.profile or saved_profile()
        plans = profile_plan(CPUFREQ, profile)
        print(f"{profile}: {len(plans)} supported CPU policies")
        for policy, settings in plans.items():
            print(policy.name, " ".join(f"{key}={value}" for key, value in settings.items()))
        return 0

    if os.geteuid() != 0:
        parser.error("applying a CPU power profile requires root")
    lock = Path("/run/ooonana/power-profile.lock")
    lock.parent.mkdir(parents=True, exist_ok=True)
    with lock.open("a") as handle:
        fcntl.flock(handle, fcntl.LOCK_EX)
        profile = args.profile or saved_profile()
        count = apply_profile(CPUFREQ, profile, CONFIG if args.profile else None)
    print(f"{profile}: applied to {count} CPU policies")
    return 0 if count or args.restore else 1


if __name__ == "__main__":
    try:
        sys.exit(main())
    except OSError as error:
        sys.exit(f"CPU power profile failed: {error}")
