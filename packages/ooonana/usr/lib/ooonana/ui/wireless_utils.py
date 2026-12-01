#!/usr/bin/env python3
"""Pure parsing and status helpers shared by the native wireless applications."""

import re
import time
import unicodedata


def radio_time():
    # NetworkManager's AP timestamps include time spent suspended.
    clock = getattr(time, "CLOCK_BOOTTIME", None)
    return time.monotonic() if clock is None else time.clock_gettime(clock)


def radio_age(timestamp, now=None):
    if timestamp is None or timestamp < 0:
        return None
    age = max(0, int((radio_time() if now is None else now) - timestamp))
    if age < 60:
        return f"{age} s ago"
    if age < 3600:
        return f"{age // 60} min ago"
    return f"{age // 3600} h ago"


def signal_age(seen_at, now=None):
    age = radio_age(seen_at, now)
    return f"Seen {age}" if age else "Signal age unknown"


def clean_display_name(value):
    text = unicodedata.normalize("NFC", str(value or ""))
    return "".join(char for char in text if char >= " " and char != "\x7f").strip()


def split_nmcli_terse(line):
    fields = []
    value = []
    escaped = False
    for char in line.rstrip("\n"):
        if escaped:
            value.append(char)
            escaped = False
        elif char == "\\":
            escaped = True
        elif char == ":":
            fields.append("".join(value))
            value = []
        else:
            value.append(char)
    if escaped:
        value.append("\\")
    fields.append("".join(value))
    return fields


def signal_percent(dbm):
    try:
        value = float(dbm)
    except (TypeError, ValueError):
        return 0
    return max(0, min(100, int(2 * (value + 100))))


def security_kind(raw):
    value = " ".join((raw or "").upper().split())
    if value in ("--", "NONE", "OPEN"):
        return "open"
    if not value:
        return "unknown"
    if "802.1X" in value or "EAP" in value or "SUITE-B" in value:
        return "enterprise"
    if "OWE" in value:
        return "owe"
    if "WEP" in value:
        return "wep"
    if any(token in value for token in ("WPA", "RSN", "SAE", "PSK")):
        return "personal"
    return "unknown"


def security_label(raw):
    kind = security_kind(raw)
    if kind == "open":
        return "Open"
    if kind == "unknown":
        return "Unknown"
    if kind == "enterprise":
        return (raw or "WPA Enterprise").replace("802.1X", "Enterprise")
    if kind == "owe":
        return "Enhanced Open (OWE)"
    return raw or kind.title()


def parse_nmcli_wifi(output):
    access_points = []
    for line in output.splitlines():
        fields = split_nmcli_terse(line)
        if len(fields) != 6:
            continue
        in_use, bssid, ssid, signal, security, device = fields
        # SSID is connection identity, not display text. Do not trim or normalize.
        if not ssid:
            continue
        signal_known = True
        try:
            strength = max(0, min(100, int(signal)))
        except ValueError:
            strength = 0
            signal_known = False
        access_points.append(
            {
                "connected": in_use == "*",
                "bssid": bssid.upper(),
                "ssid": ssid,
                "signal": strength,
                "signal_known": signal_known,
                "security": security,
                "security_kind": security_kind(security),
                "device": device,
            }
        )
    return access_points


def parse_iw_wifi(output, device=""):
    access_points = []
    current = None

    def finish():
        if not current or not current.get("ssid"):
            return
        security = current.get("security") or (
            "WEP" if current.get("privacy") else "--"
        )
        access_points.append(
            {
                "connected": False,
                "bssid": current.get("bssid", "").upper(),
                "ssid": current["ssid"],
                "signal": signal_percent(current.get("signal", -100)),
                "signal_known": "signal" in current,
                "security": security,
                "security_kind": security_kind(security),
                "device": device,
            }
        )

    for raw_line in output.splitlines():
        line = raw_line.lstrip()
        if line.startswith("BSS "):
            finish()
            bssid = line.split()[1].split("(", 1)[0]
            current = {"bssid": bssid}
        elif current is None:
            continue
        elif line.startswith("SSID:"):
            value = line.partition(":")[2]
            if value.startswith(" "):
                value = value[1:]
            # iw renders non-printable bytes (including backslash) as hex escapes.
            encoded = re.sub(r"\\x([0-9a-fA-F]{2})", lambda m: chr(int(m[1], 16)), value)
            if all(ord(char) < 128 for char in value):
                encoded = encoded.encode("latin1").decode("utf-8", errors="surrogateescape")
            current["ssid"] = encoded
        elif line.startswith("signal:"):
            current["signal"] = line.split(":", 1)[1].strip().split()[0]
        elif line.startswith("capability:") and "Privacy" in line:
            current["privacy"] = True
        elif line in ("RSN:", "WPA:"):
            current["security"] = "WPA"
        elif "Authentication suites:" in line:
            suite = line.split(":", 1)[1].strip()
            if "802.1X" in suite:
                current["security"] = "WPA2 802.1X"
            elif "SAE" in suite:
                current["security"] = "WPA3 SAE"
            elif "OWE" in suite:
                current["security"] = "OWE"
            elif "PSK" in suite and current.get("security") == "WPA":
                current["security"] = "WPA2 PSK"
    finish()
    return access_points


def group_wifi_access_points(access_points):
    groups = {}
    for ap in access_points:
        ssid = ap.get("ssid", "")
        if not ssid:
            continue
        groups.setdefault(ssid, []).append(ap)

    result = []
    preference = {"enterprise": 5, "personal": 4, "owe": 3, "wep": 2, "open": 1, "unknown": 0}
    for ssid, members in groups.items():
        ordered = sorted(
            members,
            key=lambda item: (
                bool(item.get("connected")),
                preference.get(item.get("security_kind"), 0),
                item.get("signal", 0),
            ),
            reverse=True,
        )
        selected = dict(ordered[0])
        labels = []
        kinds = set()
        for member in ordered:
            label = security_label(member.get("security"))
            if label not in labels:
                labels.append(label)
            kinds.add(member.get("security_kind", "unknown"))
        selected["access_points"] = ordered
        selected["ap_count"] = len(ordered)
        selected["connected"] = any(item.get("connected") for item in ordered)
        strongest = max(ordered, key=lambda item: (item.get("signal_known", True), item.get("signal", 0)))
        selected["signal"] = strongest.get("signal", 0)
        selected["signal_known"] = strongest.get("signal_known", True)
        selected["seen_at"] = strongest.get("seen_at")
        selected["mixed_security"] = len(kinds) > 1
        selected["security_label"] = (
            "Mixed: " + " / ".join(labels) if len(kinds) > 1 else labels[0]
        )
        result.append(selected)
    return sorted(result, key=lambda item: (item["connected"], item["signal"]), reverse=True)


def wifi_profile_rows(networks, profiles):
    """Match saved profiles to the advertised security before grouping them."""
    visible = {item["ssid"]: dict(item, row_key="network:" + item["ssid"]) for item in networks}
    offline = []
    for profile in sorted(profiles, key=lambda item: (-item["timestamp"], item["name"].casefold(), item["uuid"])):
        ssid = profile["ssid"]
        network = visible.get(ssid)
        if network is not None and network["security_kind"] == profile["security_kind"]:
            if "profile" not in network:
                network["profile"] = profile
                network["row_key"] = "profile:" + profile["uuid"]
        else:
            offline.append(dict(ssid=ssid or profile["name"], profile=profile, row_key="profile:" + profile["uuid"],
                                connected=False, ap_count=0, signal=0, signal_known=False,
                                security_label=profile["security_label"]))
    return [*visible.values(), *offline]


def bluetooth_rssi(value):
    # bluetoothctl prints the signed decimal value after its hex rendering.
    match = re.fullmatch(r"(?:0x[0-9a-f]+ \((-?\d+)\)|(-?\d+))", value.strip(), re.IGNORECASE)
    return int(match.group(1) or match.group(2)) if match else None


def parse_bluetooth_info(output):
    values = {
        "paired": False,
        "trusted": False,
        "connected": False,
        "services_resolved": False,
        "rssi": None,
        "name": "",
        "alias": "",
        "icon": "",
    }
    for raw_line in output.splitlines():
        line = raw_line.strip()
        if ":" not in line:
            continue
        key, value = (part.strip() for part in line.split(":", 1))
        lowered = value.lower()
        if key in ("Paired", "Trusted", "Connected", "ServicesResolved"):
            normalized = "services_resolved" if key == "ServicesResolved" else key.lower()
            values[normalized] = lowered == "yes"
        elif key == "RSSI":
            values["rssi"] = bluetooth_rssi(value)
        elif key.lower() in ("name", "alias", "icon"):
            values[key.lower()] = clean_display_name(value)
    values["signal"] = signal_percent(values["rssi"]) if values["rssi"] is not None else 0
    return values


def parse_bluetooth_scan(output):
    """Parse bluetoothctl discovery events, including transient RSSI values."""
    devices = {}
    ansi = re.compile(r"\x1b\[[0-9;?]*[ -/]*[@-~]")
    event = re.compile(
        r"^\[(NEW|CHG|DEL)\]\s+Device\s+([0-9A-Fa-f:]{17})(?:\s+(.*))?$"
    )
    for raw_line in output.splitlines():
        line = ansi.sub("", raw_line).strip()
        match = event.match(line)
        if not match:
            continue
        event_type, address, detail = match.groups()
        address = address.upper()
        if event_type == "DEL":
            devices.pop(address, None)
            continue
        detail = (detail or "").strip()
        values = devices.setdefault(
            address,
            {"address": address, "name": address, "rssi": None, "signal": 0},
        )
        if detail.startswith("RSSI:"):
            rssi = bluetooth_rssi(detail.split(":", 1)[1])
            if rssi is not None:
                values["rssi"] = rssi
                values["signal"] = signal_percent(values["rssi"])
        elif detail.startswith(("Name:", "Alias:")):
            values["name"] = clean_display_name(detail.split(":", 1)[1]) or address
        elif detail and ":" not in detail:
            values["name"] = clean_display_name(detail)
    return devices


def parse_ip_neighbors(output, interfaces=None):
    """Return usable LAN peers from `ip neigh show` output."""
    neighbors = []
    seen = set()
    ignored_states = {"FAILED", "INCOMPLETE", "NOARP"}
    for raw_line in output.splitlines():
        fields = raw_line.split()
        if len(fields) < 5 or "lladdr" not in fields:
            continue
        state = fields[-1].upper()
        if state in ignored_states:
            continue
        mac_index = fields.index("lladdr") + 1
        if mac_index >= len(fields):
            continue
        device_index = fields.index("dev") + 1 if "dev" in fields else len(fields)
        interface = fields[device_index] if device_index < len(fields) else ""
        if interfaces is not None and interface not in interfaces:
            continue
        address = fields[mac_index].upper()
        if address in seen:
            continue
        seen.add(address)
        neighbors.append(
            {
                "address": address,
                "name": f"{fields[0]} ({interface})" if interface else fields[0],
                "state": state,
            }
        )
    return neighbors
