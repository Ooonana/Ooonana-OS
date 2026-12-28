# Hardware regression gate

## Record the image before testing

Record the actual ISO SHA-256, firmware mode, Live or Persistent USB choice,
`uname -r`, `ooonana version` and the device model. The Core package version
alone cannot identify boot media. Match the image against its own checksum
in [the USB guide](rufus-usb.md). The [candidate record](release-readiness.md)
separates host preflights from actual hardware tests.

## Test boundaries

Run on newly built physical USB, then confirmed installed target. WSL/VM tests
prove software paths only. Keep screenshots/logs private unless sanitized.
Audio backend stays enabled. Automated checks never play sound.

## Read-only evidence

Start with ordinary Live mode. Wait two minutes at the desktop, open just
one terminal and let the sample finish before moving the mouse or launching
other apps. Record the result privately before rebooting. Repeat under the
same conditions after any update. Keep the USB connected until power is off.

```sh
uname -a
ooonana version
ooonana-health --sample 30 --json
ooonana-health --json
ooonana-service-status
ooonana-memory status
ooonana-persistence status
free -h
lsblk -o NAME,FSTYPE,MOUNTPOINTS,RO
```

- [ ] Record image checksum, core/kernel versions, machine and boot mode.
- [ ] BIOS/UEFI live boot and safe-graphics entry reach desktop.
- [ ] Internal SSD and unrelated USB/SD untouched during live boot.
- [ ] Persistence uses only matching boot USB partition.
- [ ] New/legacy ISO base mismatch refuses saved overlay without clearing data.
- [ ] Clean shutdown logs persistence read-only/cleanup markers; saved data returns.
- [ ] Silent low-space/read-only warning appears; unrelated files never deleted.
- [ ] Offline verified backup and data-only migration preserve previous overlay.
- [ ] Installer dry-run lists chosen target; password login enters UID 1000.
- [ ] Hover never focuses; dock click restores correct app session.
- [ ] Preview/right-click controls work; hidden windows stay minimized until clicked.
- [ ] Overlapping/hidden-tab windows show no controls targeting covered clients.
- [ ] Alt+F4 closes correct window; Alt+F10 enters/exits fullscreen.
- [ ] From fullscreen, Alt+Space opens window actions, Super+M minimizes, and Super+R restores and starts resize.
- [ ] Touchpad scrolls vertically and horizontally with two fingers. Two-finger tap opens the context menu and three-finger tap middle-clicks on supported pads.
- [ ] Three-finger horizontal swipe switches workspaces when the app does not handle it. Pinch-zoom works in apps with X11 gesture support.
- [ ] Brightness keys and Control Center change the internal display backlight. Check reported device with `brightnessctl --class=backlight -l`.
- [ ] Normal and Persistent Live shut down from the Power menu. If shutdown stalls, record the last on-screen stage and boot mode.
- [ ] Panel fits 1280, 1024 and 768 widths; AI and essential controls remain reachable.
- [ ] Wi-Fi reconnect after suspend; enterprise profiles validate expected certificates.
- [ ] Bluetooth controller, pairing, reconnect and suspend tested with real device.
- [ ] Audio readiness checked; audible playback manual, only when explicitly permitted.
- [ ] Available RAM/cgroup limits, actual zram consumption and idle processes recorded.
- [ ] CPU/GPU/SSD temperatures and fans match hardware; unavailable counters labeled.
- [ ] OpenVINO model load/generation tested; record device/model/context/RAM/errors.
- [ ] Minor update preserves custom config; failed health check restores payload.
- [ ] Signing enrollment remains deferred until explicit trust decision; key stays local.

Readiness means endpoint responds, not successful wireless/audio/inference.
No formatting, writable mounts, stress tests or fan-curve changes during diagnostics.

## Current access boundary

Windows device presence and WSL service replies do not validate Ooonana's physical
drivers. WSL exposes virtual Ethernet/audio and its own host kernel; absent radio,
DRM or fan counters must not be reported as hardware test passes.

On the fresh USB desktop, run as the desktop user; these commands inspect only:

```sh
ooonana-health --json
ooonana-service-status
nmcli -t -f DEVICE,TYPE,STATE device status
timeout 10 bluetoothctl show
wpctl status
```

If a helper is absent, record that rather than installing/restarting services as
part of diagnostics. Pairing/reconnecting, slider/device changes, suspend/resume,
GPU rendering and actual thermal/fan readings still need direct observation.
No playback, recording, radio enable/disable or PWM/fan-control writes are implied.
Logs can contain personal device names; review before sharing publicly.
