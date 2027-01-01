# Hardware regression gate

## USB test order for the 0.10.13.x image series

Record the USB image and the installed Core version separately. Test the
normal power buttons and `bunana --restart` with the desktop running.
Check that `fastfetch` shows Ooonana OS and its installed package count.
Review both force dialogs with **Cancel** to keep the storage intact.

Keep the USB connected until shutdown finishes. Leave the installer and
unrelated drives alone. If the expected saved storage is missing, stop
before creating, formatting or repairing anything.

1. **Normal Live.** Choose **Try Ooonana** from a cold boot. Confirm i3
   opens automatically. If a root prompt appears first, [capture the boot
   logs](rufus-usb.md#if-live-opens-a-root-console). In a desktop terminal,
   check that `id -un` prints `ooonana` and `ooonana doctor` reports a
   working session bus. Check the display, keyboard and touchpad. Take the
   idle sample below after two minutes. Check that unrelated drives have
   no writable mounts. Create a uniquely named temporary file in Home.
   Shut down from the Power menu and confirm the laptop powers off.
2. **Persistent USB.** Run `ooonana-persistence status` and `df -h /`.
   Confirm the expected USB store is active and writable with space
   available. The temporary file from Normal Live should be absent.
   Check an existing saved file and create a new small test file.
3. **Update and restart.** Connect Wi-Fi. Run `ooonana update && ooonana upgrade --dry-run`.
   Review the plan, then run `ooonana upgrade` if needed. Reboot into
   Persistent USB. Verify `ooonana version`, the saved file, a changed
   setting and Wi-Fi reconnect. Repeat the dry run to check for pending
   packages. Repeat the refresh and confirm unchanged sources use the cache.
   Minimize Task Manager, then restore it and check that CPU readings resume.
   The Core update leaves the boot image and kernel unchanged.
4. **Clear Glass and windows.** Compare Clear Glass, Graphite and Paper
   at the same resolution. Drag and resize Settings and Chromium for
   ten seconds each over wallpaper and another window. Note stutter,
   CPU use and whether blur returns after release. In Settings → Appearance
   compare Balanced with Strong, Low and Off. Verify Off keeps the tint,
   the preference survives a persistent reboot, and Graphite and Paper
   hide the blur control. Check panel, dock,
   right-click, minimize, exact restore, fullscreen and workspace changes.
   Compare with Core 0.10.12.10 if you recorded a baseline before upgrading.
5. **Devices and sleep.** Check touchpad gestures, keyboard and Korean
   input, brightness keys and slider, Wi-Fi reconnect, Bluetooth pairing
   and silent audio routing. Check Task Manager, memory, GPU, temperature,
   fans and external display hotplug where available. Lock, unlock,
   suspend, wake and recheck the devices.
6. **Shutdown and isolation.** Shut down from Persistent USB. Record the
   last displayed message and elapsed time if it hangs. Boot Normal Live
   again and confirm neither test file appears. Return to Persistent USB
   and confirm the saved file and upgraded version survived.

Keep full-storage, interrupted upgrade, power-loss and restore exercises
for a **separate disposable test copy** with a verified offline backup.
Do not unplug the working USB while it is running. See
[persistence safety and recovery](persistent-usb-safety.md).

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
