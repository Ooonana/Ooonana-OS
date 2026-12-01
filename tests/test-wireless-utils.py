#!/usr/bin/env python3
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "packages/ooonana/usr/lib/ooonana/ui"))

from wireless_utils import (  # noqa: E402
    clean_display_name,
    group_wifi_access_points,
    parse_bluetooth_info,
    parse_bluetooth_scan,
    parse_iw_wifi,
    parse_ip_neighbors,
    parse_nmcli_wifi,
    security_kind,
    signal_age,
    split_nmcli_terse,
    wifi_profile_rows,
)


def check(condition, detail):
    if not condition:
        raise AssertionError(detail)


fields = split_nmcli_terse(r"*:AA\:BB\:CC\:DD\:EE\:01:School\:Main:82:WPA2 802.1X:wlan0")
check(fields[1] == "AA:BB:CC:DD:EE:01", "escaped BSSID")
check(fields[2] == "School:Main", "escaped SSID")

raw = "\n".join(
    (
        r"*:AA\:BB\:CC\:DD\:EE\:01:School WiFi:82:WPA2 802.1X:wlan0",
        r":AA\:BB\:CC\:DD\:EE\:02:School WiFi:63:WPA2 802.1X:wlan0",
        r":AA\:BB\:CC\:DD\:EE\:03:Cafe:70:--:wlan0",
    )
)
access_points = parse_nmcli_wifi(raw)
check(len(access_points) == 3, "nmcli access-point parsing")
grouped = group_wifi_access_points(access_points)
check(len(grouped) == 2, "duplicate SSIDs grouped")
school = next(item for item in grouped if item["ssid"] == "School WiFi")
check(school["ap_count"] == 2, "access-point count")
check(school["security_kind"] == "enterprise", "enterprise classification")
check(school["bssid"] == "AA:BB:CC:DD:EE:01", "strongest connected BSSID")

mixed = group_wifi_access_points(
    parse_nmcli_wifi(
        r":00\:00\:00\:00\:00\:01:Mixed:90:--:wlan0" + "\n" +
        r":00\:00\:00\:00\:00\:02:Mixed:55:WPA2 PSK:wlan0"
    )
)[0]
check(mixed["mixed_security"], "mixed security warning")
check(mixed["security_kind"] == "personal", "secured BSSID preferred")
check(security_kind("") == "unknown", "missing security must not become open")

iw_output = """
BSS aa:bb:cc:dd:ee:10(on wlan0)
        signal: -48.00 dBm
        capability: ESS Privacy (0x0011)
        SSID: Campus
        RSN:
                Authentication suites: IEEE 802.1X
"""
iw = parse_iw_wifi(iw_output, "wlan0")
check(iw[0]["security_kind"] == "enterprise", "iw enterprise parsing")
check(iw[0]["bssid"] == "AA:BB:CC:DD:EE:10", "iw BSSID parsing")

neighbors = parse_ip_neighbors(
    "192.168.1.2 dev wlan0 lladdr aa:bb:cc:dd:ee:ff REACHABLE\n"
    "192.168.1.3 dev wlan0 INCOMPLETE\n"
)
check(len(neighbors) == 1, "reachable neighbor parsing")
check(neighbors[0]["address"] == "AA:BB:CC:DD:EE:FF", "neighbor address normalization")
neighbors = parse_ip_neighbors(
    "192.0.2.2 dev eth0 lladdr aa:bb:cc:dd:ee:ff STALE\n"
    "192.0.2.3 dev wlan0 lladdr aa:bb:cc:dd:ee:ff REACHABLE",
    ["wlan0"],
)
check(len(neighbors) == 1 and "wlan0" in neighbors[0]["name"], "Wi-Fi map peers scoped to Wi-Fi")

bluetooth = parse_bluetooth_info(
    "Alias: Headphones\nPaired: yes\nTrusted: yes\nConnected: no\nServicesResolved: yes\nRSSI: -45\n"
)
check(bluetooth["paired"] and bluetooth["trusted"], "Bluetooth state parsing")
check(not bluetooth["connected"] and bluetooth["signal"] > 0, "Bluetooth RSSI parsing")
check(parse_bluetooth_info("RSSI: 0xffffffb4 (-76)")["rssi"] == -76,
      "signed hex and decimal RSSI from BlueZ")
check(bluetooth["services_resolved"], "Bluetooth service resolution parsing")

scan = parse_bluetooth_scan(
    "[NEW] Device AA:BB:CC:DD:EE:01 Headphones\n"
    "[CHG] Device AA:BB:CC:DD:EE:01 Alias: Lab Headphones\n"
    "[CHG] Device AA:BB:CC:DD:EE:01 RSSI: -52\n"
    "[NEW] Device AA:BB:CC:DD:EE:02 Keyboard\n"
)
check(scan["AA:BB:CC:DD:EE:01"]["name"] == "Lab Headphones", "Bluetooth scan alias")
check(scan["AA:BB:CC:DD:EE:01"]["signal"] > 0, "Bluetooth scan RSSI")
check(scan["AA:BB:CC:DD:EE:02"]["rssi"] is None, "Bluetooth unknown RSSI retained")
scan = parse_bluetooth_scan(
    "[CHG] Device AA:BB:CC:DD:EE:01 RSSI: 0xff9b (-101)\n"
    "[NEW] Device AA:BB:CC:DD:EE:02 Fixture\n"
    "[DEL] Device AA:BB:CC:DD:EE:02 Fixture"
)
check(scan["AA:BB:CC:DD:EE:01"]["rssi"] == -101 and scan["AA:BB:CC:DD:EE:01"]["signal"] == 0,
      "weak Bluetooth readings are still measured")
check("AA:BB:CC:DD:EE:02" not in scan, "removed discovery entries stay out of the map")

korean = parse_bluetooth_info("Alias: \ud5e4\ub4dc\ud3f0\nConnected: yes\n")
check(korean["alias"] == "\ud5e4\ub4dc\ud3f0", "Korean Bluetooth name preserved")
check(clean_display_name("  \ud5e4\ub4dc\ud3f0\x00  ") == "\ud5e4\ub4dc\ud3f0", "control bytes removed from device name")

names = [" Cafe ", "Cafe", "Café", "Cafe\u0301", "  "]
aps = parse_nmcli_wifi("\n".join(
    f":AA\\:BB\\:CC\\:DD\\:EE\\:01:{name}:80:WPA2:wlan0" for name in names
))
check([ap["ssid"] for ap in aps] == names, "SSID identity must not be normalized")
check(len(group_wifi_access_points(aps)) == len(names), "distinct SSIDs must not merge")
iw = parse_iw_wifi("BSS aa:bb:cc:dd:ee:01(on wlan0)\n\tSSID:  Cafe \n\tRSN:\n")
check(iw[0]["ssid"] == " Cafe ", "iw preserves SSID spaces")
iw = parse_iw_wifi("BSS aa:bb:cc:dd:ee:01(on wlan0)\n\tSSID: Caf\\xc3\\xa9\n")
check(iw[0]["ssid"] == "Café", "iw decodes escaped UTF-8")

secure = dict(ssid="Cafe", security_kind="personal", security_label="WPA2", signal=62, seen_at=10)
open_ap = dict(ssid="Cafe", security_kind="open", security_label="Open", signal=95, seen_at=15)
networks = group_wifi_access_points([open_ap, secure])
check(networks[0]["security_kind"] == "personal", "Mixed SSIDs prefer the secured access point")
check((networks[0]["signal"], networks[0]["seen_at"]) == (95, 15), "Scan age follows displayed strength")
profiles = [
    dict(secure, uuid="recent", name="Daily", timestamp=12),
    dict(secure, uuid="older", name="Old", timestamp=9),
    dict(open_ap, uuid="open", name="Open clone", timestamp=13),
    dict(secure, ssid=" Cafe ", uuid="spaces", name="Different SSID", timestamp=5),
]
visible, incompatible, offline = wifi_profile_rows(networks, profiles)
check(visible["profile"]["uuid"] == "recent", "Visible profile uses exact identity and latest matching profile")
check(incompatible["row_key"] == "profile:open" and not incompatible["ap_count"],
      "Mixed security never auto-selects the open profile")
check(offline["row_key"] == "profile:spaces" and not offline["signal_known"], "Offline profile keeps exact SSID")
check(signal_age(-1, 123) == "Signal age unknown" and signal_age(123, 122) == "Seen 0 s ago" and
      signal_age(10, 135) == "Seen 2 min ago", "Signal age handles missing and stale samples")

print("ok wireless-utils")
