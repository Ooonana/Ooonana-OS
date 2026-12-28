"""Available physical/cgroup memory for UI hints; swap is never extra RAM."""
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from cgroup_memory import constrain_memory


def available_ram(proc=Path("/proc/meminfo"), cgroup=None, *,
                  membership=Path("/proc/self/cgroup"), mountinfo=Path("/proc/self/mountinfo")):
    try:
        fields = {}
        for line in proc.read_text().splitlines():
            key, _, raw = line.partition(":")
            if key in {"MemTotal", "MemAvailable"}:
                fields[key] = int(raw.split()[0]) * 1024
        total, available = fields["MemTotal"], fields["MemAvailable"]
    except (OSError, KeyError, IndexError, ValueError):
        return None
    if total <= 0 or not 0 <= available <= total:
        return None
    total, available = constrain_memory(total, available, membership, mountinfo, cgroup)
    return {"available": available, "total": total, "low": available < max(512 * 1024**2, total // 10)}


def memory_caption(info):
    if info is None:
        return "RAM unavailable"
    return f"{info['available'] / 1024**3:.1f} GiB RAM available" + (" · low" if info["low"] else "")
