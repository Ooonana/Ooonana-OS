#!/bin/sh
set -eu

ROOT="$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)"
# shellcheck source=../scripts/lib/verification-media.sh
. "$ROOT/scripts/lib/verification-media.sh"
ISO="$ROOT/../release-current/ooonana-full-i3.iso"
WORK="${TMPDIR:-/var/tmp}/ooonana-qemu-service-smoke.$$"
ALPINE="https://dl-cdn.alpinelinux.org/alpine/v3.20"
USE_ISO_RUNTIME=0
WITHOUT_CHROMIUM=0
QEMU_TIMEOUT="${OOONANA_QEMU_SERVICE_TIMEOUT:-1800}"
QEMU_ACCEL="${OOONANA_QEMU_ACCEL:-}"
QEMU_MEMORY="${OOONANA_QEMU_MEMORY:-1536}"
QEMU_PID=""

while [ "$#" -gt 0 ]; do
  case "$1" in
    --iso-runtime) USE_ISO_RUNTIME=1; shift ;;
    --without-chromium) WITHOUT_CHROMIUM=1; shift ;;
    -h|--help)
      echo "usage: tests/qemu-service-smoke.sh [--iso-runtime] [--without-chromium] [ISO]"
      exit 0
      ;;
    -*) echo "FAIL: unknown option: $1" >&2; exit 1 ;;
    *) ISO="$1"; shift ;;
  esac
done

fail() {
  echo "FAIL: $*" >&2
  exit 1
}

assert_service_smoke_result() {
  ! grep -q 'OOONANA_SERVICE_SMOKE_FAIL' "$1" || fail "QEMU service assertion failed"
  verification_guest_log_ok "$1" ||
    fail "QEMU guest storage/memory/kernel failure; success markers are insufficient"
  [ "$2" -eq 0 ] || fail "QEMU service guest did not exit cleanly (rc=$2)"
  # Serial tty output uses CRLF; match complete markers with trailing whitespace.
  grep -q '^OOONANA_SERVICE_SMOKE_OK[[:space:]]*$' "$1" || fail "QEMU service smoke did not finish"
  grep -q '^OOONANA_BUNANA_SHUTDOWN_BEGIN[[:space:]]*$' "$1" || fail "bunana shutdown not reached"
  grep -q '^OOONANA_SHUTDOWN_CLEANUP_DONE[[:space:]]*$' "$1" || fail "init shutdown cleanup did not finish"
  grep -q 'reboot: Power down[[:space:]]*$' "$1" || fail "guest did not power off"
}

cleanup() {
  if [ -n "$QEMU_PID" ] && kill -0 "$QEMU_PID" 2>/dev/null; then
    kill "$QEMU_PID" 2>/dev/null || true
    wait "$QEMU_PID" 2>/dev/null || true
  fi
  if [ -s "$WORK/qemu.log" ]; then
    evidence_dir="${OOONANA_QEMU_SERVICE_EVIDENCE_DIR:-${TMPDIR:-/var/tmp}/ooonana-qemu-service-history}"
    if mkdir -p "$evidence_dir" &&
       evidence_log="$(mktemp "$evidence_dir/service.XXXXXXXX.log")" &&
       cp "$WORK/qemu.log" "$evidence_log"; then
      printf '[qemu-service] serial evidence retained: %s\n' "$evidence_log"
    else
      printf '[qemu-service] warning: could not retain serial evidence\n' >&2
    fi
  fi
  cleanup_ram_media || return 1
  rm -rf "$WORK"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

command -v qemu-system-x86_64 >/dev/null 2>&1 || fail "qemu-system-x86_64 missing"
command -v xorriso >/dev/null 2>&1 || fail "xorriso missing"
command -v cpio >/dev/null 2>&1 || fail "cpio missing"
[ -f "$ISO" ] || fail "ISO missing: $ISO"
case "$QEMU_TIMEOUT" in
  ''|*[!0-9]*) fail "invalid Ooonana QEMU service timeout: $QEMU_TIMEOUT" ;;
esac
[ "$QEMU_TIMEOUT" -ge 60 ] || fail "Ooonana QEMU service timeout must be at least 60 seconds"
case "$QEMU_MEMORY" in
  ''|*[!0-9]*) fail "invalid Ooonana QEMU service memory: $QEMU_MEMORY" ;;
esac
[ "$QEMU_MEMORY" -ge 1024 ] || fail "Ooonana QEMU service memory must be at least 1024 MiB"
if [ -z "$QEMU_ACCEL" ]; then
  if [ -c /dev/kvm ] && [ -r /dev/kvm ] && [ -w /dev/kvm ]; then
    QEMU_ACCEL=kvm
  else
    QEMU_ACCEL=tcg,thread=multi
  fi
fi

if [ "${OOONANA_QEMU_SERVICE_RAM_MEDIA:-0}" = 1 ]; then
  prepare_ram_media "$ISO" "$QEMU_MEMORY" || fail "RAM media preparation"
  ISO="$RAM_MEDIA_ISO"
fi

mkdir -p "$WORK/patch/smoke-root"
echo "[qemu-service] extracting ISO runtime"
xorriso -osirrox on -indev "$ISO" \
  -extract /boot/live-initramfs.cpio.gz "$WORK/live-initramfs.cpio.gz" \
  -extract /boot/vmlinuz "$WORK/vmlinuz" >/dev/null 2>&1
gzip -dc "$WORK/live-initramfs.cpio.gz" |
  cpio -i --to-stdout init >"$WORK/patch/init" 2>/dev/null

extract_block() {
  marker="$1"
  output="$2"
  awk -v marker="$marker" '
    index($0, marker) { capture=1; next }
    capture && $0 == "EOF" { exit }
    capture { print }
  ' "$ROOT/scripts/build-full-i3-rootfs.sh" >"$output"
  [ -s "$output" ] || fail "cannot extract $marker"
  chmod 0755 "$output"
}

if [ "$USE_ISO_RUNTIME" -eq 0 ]; then
  mkdir -p "$WORK/patch/smoke-root/usr/bin" \
    "$WORK/patch/smoke-root/usr/lib/ooonana" \
    "$WORK/patch/smoke-root/etc/sudoers.d"
  cp -a "$ROOT/packages/ooonana/usr/lib/ooonana/ui" \
    "$WORK/patch/smoke-root/usr/lib/ooonana/ui"
  install -D -m 0644 "$ROOT/packages/ooonana/usr/lib/ooonana/service_status.py" \
    "$WORK/patch/smoke-root/usr/lib/ooonana/service_status.py"
  install -D -m 0644 "$ROOT/branding/i3/config" "$WORK/patch/smoke-root/etc/i3/config"
  extract_block 'ROOTFS/usr/bin/ooonana-service-repair' "$WORK/patch/smoke-root/usr/bin/ooonana-service-repair"
  extract_block 'ROOTFS/usr/bin/ooonana-service-watchdog' "$WORK/patch/smoke-root/usr/bin/ooonana-service-watchdog"
  extract_block 'ROOTFS/usr/bin/ooonana-run-admin' "$WORK/patch/smoke-root/usr/bin/ooonana-run-admin"
  extract_block 'ROOTFS/usr/bin/ooonana-rofi-power' "$WORK/patch/smoke-root/usr/bin/ooonana-rofi-power"
  extract_block 'ROOTFS/usr/bin/ooonana-power-menu' "$WORK/patch/smoke-root/usr/bin/ooonana-power-menu"
  install -m 0755 "$ROOT/packages/ooonana/usr/bin/bunana" "$WORK/patch/smoke-root/usr/bin/bunana"
  install -m 0755 "$ROOT/packages/ooonana/usr/bin/ooonana-audio-start" "$WORK/patch/smoke-root/usr/bin/ooonana-audio-start"
  install -m 0755 "$ROOT/packages/ooonana/usr/bin/ooonana-media-control" "$WORK/patch/smoke-root/usr/bin/ooonana-media-control"
  install -m 0755 "$ROOT/packages/ooonana/usr/bin/ooonana-media-status" "$WORK/patch/smoke-root/usr/bin/ooonana-media-status"

  for url in \
    "$ALPINE/community/x86_64/sudo-1.9.15_p5-r0.apk" \
    "$ALPINE/main/x86_64/dbus-daemon-launch-helper-1.14.10-r1.apk" \
    "$ALPINE/main/x86_64/util-linux-login-2.40.1-r1.apk" \
    "$ALPINE/community/x86_64/pulseaudio-17.0-r0.apk" \
    "$ALPINE/community/x86_64/pulseaudio-utils-17.0-r0.apk" \
    "$ALPINE/community/x86_64/pulseaudio-alsa-17.0-r0.apk" \
    "$ALPINE/community/x86_64/pulseaudio-bluez-17.0-r0.apk"; do
    apk="$WORK/${url##*/}"
    wget -q -O "$apk" "$url"
    tar --warning=no-unknown-keyword --exclude=.PKGINFO --exclude='.SIGN.*' \
      -xzf "$apk" -C "$WORK/patch/smoke-root"
  done
  printf '%%wheel ALL=(ALL:ALL) NOPASSWD: ALL\n' >"$WORK/patch/smoke-root/etc/sudoers.d/ooonana"
  chmod 0440 "$WORK/patch/smoke-root/etc/sudoers.d/ooonana"
  chown 0:81 "$WORK/patch/smoke-root/usr/libexec/dbus-daemon-launch-helper"
  chmod 4750 "$WORK/patch/smoke-root/usr/libexec/dbus-daemon-launch-helper"
  chmod 4755 "$WORK/patch/smoke-root/usr/bin/sudo" "$WORK/patch/smoke-root/bin/su"
fi

awk '
  $0 == "  exec sh" && !patched_init_failure {
    print "  echo OOONANA_SERVICE_SMOKE_FAIL: live init failure"
    print "  /bin/busybox poweroff -f"
    print "  exit 1"
    patched_init_failure=1
    next
  }
  $0 == "prepare_shutdown_root" || $0 == "exec switch_root /newroot /sbin/init" {
    print "/bin/busybox cp -a /smoke-root/. /newroot/"
    print "/bin/busybox cp /ooonana-service-smoke /newroot/usr/bin/ooonana-service-smoke"
    print "/bin/busybox chmod 0755 /newroot/usr/bin/ooonana-service-smoke"
    # Preserve packaged PID1 and verified shutdown hook; replace startup only.
    print "if ! /bin/busybox grep -qx '\''::shutdown:/usr/bin/ooonana-shutdown-cleanup --from-init'\'' /newroot/etc/inittab; then"
    print "  echo OOONANA_SERVICE_SMOKE_FAIL: packaged init shutdown hook missing"
    print "  /bin/busybox poweroff -f"
    print "  exit 1"
    print "fi"
    print "printf '\''%s\\n'\'' '\''::once:/usr/bin/ooonana-service-smoke'\'' '\''::shutdown:/usr/bin/ooonana-shutdown-cleanup --from-init'\'' >/newroot/etc/inittab"
  }
  { print }
' "$WORK/patch/init" >"$WORK/patch/init.new"
mv "$WORK/patch/init.new" "$WORK/patch/init"
chmod 0755 "$WORK/patch/init"

{
  printf '#!/bin/sh\nWITHOUT_CHROMIUM=%s\n' "$WITHOUT_CHROMIUM"
  cat <<'SMOKE'
set -u
exec </dev/ttyS0 >/dev/ttyS0 2>&1
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
export PATH

fail() {
  echo "OOONANA_SERVICE_SMOKE_FAIL: $*"
  echo '--- services.log ---'
  cat /var/log/ooonana-services.log 2>/dev/null || true
  echo '--- NetworkManager.log ---'
  tail -100 /var/log/NetworkManager.log 2>/dev/null || true
  echo '--- bluetoothd.log ---'
  tail -100 /var/log/bluetoothd.log 2>/dev/null || true
  echo '--- service-watchdog.log ---'
  tail -100 /var/log/ooonana-service-watchdog.log 2>/dev/null || true
  echo '--- processes/memory/kernel ---'
  /bin/busybox ps 2>/dev/null || true
  /bin/busybox free -m 2>/dev/null || true
  /bin/busybox dmesg | tail -80
  /sbin/poweroff -f
  exit 1
}

step() {
  echo "OOONANA_SERVICE_SMOKE_STEP: $*"
}

echo OOONANA_SERVICE_SMOKE_BEGIN
step command-audit
case "$(readlink /proc/1/exe)" in
  /bin/busybox|/mnt/ooonana-shutdown/bin/busybox|/mnt/ooonana-shutdown/lib/ld-musl-x86_64.so.1) ;;
  *) fail "PID1 is not BusyBox init" ;;
esac
case "$(tr '\000' ' ' </proc/1/cmdline)" in
  '/bin/busybox init '|'/sbin/init '|'init '*|'/mnt/ooonana-shutdown/bin/busybox init '|'/mnt/ooonana-shutdown/lib/ld-musl-x86_64.so.1 /mnt/ooonana-shutdown/bin/busybox init ') ;;
  *) fail "PID1 is not an init command" ;;
esac
for command in \
  dbus-daemon dbus-run-session NetworkManager nmcli bluetoothctl ooonana-service-watchdog \
  doas sudo su aplay pulseaudio pactl ooonana-audio-start mpd mpc \
  ooonana-media-control ooonana-media-status ooonana-browser \
  python3 Xorg startx i3 rofi polybar alacritty xterm nemo; do
  command -v "$command" >/dev/null 2>&1 || fail "missing $command"
done
bluetoothd_path=""
for bluetoothd_path in \
  /usr/lib/bluetooth/bluetoothd \
  /usr/libexec/bluetooth/bluetoothd \
  /usr/sbin/bluetoothd \
  "$(command -v bluetoothd 2>/dev/null || true)"; do
  if [ -x "$bluetoothd_path" ]; then
    break
  fi
done
[ -n "$bluetoothd_path" ] || fail "missing bluetoothd"
[ "$(stat -c %a /usr/bin/doas)" = 4755 ] || fail "doas mode"
[ "$(stat -c %a /usr/bin/sudo)" = 4755 ] || fail "sudo mode"
[ "$(stat -c %a /bin/su)" = 4755 ] || fail "su mode"
[ "$(stat -c %a /usr/libexec/dbus-daemon-launch-helper)" = 4750 ] || fail "D-Bus launch helper mode"
[ "$(stat -c %g /usr/libexec/dbus-daemon-launch-helper)" = 81 ] || fail "D-Bus launch helper group"

step service-repair
# Normal boot keeps a watchdog alive after delayed startup. Give cold-media
# daemons bounded retries here too, but retain every endpoint and fault check.
service_attempt=0
while ! /usr/bin/ooonana-service-repair boot; do
  service_attempt=$((service_attempt + 1))
  [ "$service_attempt" -lt 3 ] || fail "service repair"
  echo "OOONANA_SERVICE_SMOKE_STEP: waiting for service startup ($service_attempt/3)"
  sleep 2
done
/usr/bin/ooonana-service-repair force-wifi || fail "forced Wi-Fi repair"
/usr/bin/ooonana-service-repair force-bluetooth || fail "forced Bluetooth repair"
/usr/bin/ooonana-service-repair status
machine_id="$(cat /etc/machine-id 2>/dev/null || true)"
[ "${#machine_id}" -eq 32 ] || fail "machine ID length"
[ "$machine_id" != 11111111111111111111111111111111 ] || fail "placeholder machine ID"
/bin/busybox cmp -s /etc/machine-id /var/lib/dbus/machine-id || fail "D-Bus machine ID mismatch"
grep -q '^pulse:' /etc/passwd || fail "PulseAudio service identity"
grep -q '^pulse-access:' /etc/group || fail "PulseAudio access group"
if grep -q 'Unknown username' /var/log/ooonana-services.log 2>/dev/null; then
  fail "D-Bus configuration references missing user"
fi
/bin/busybox pidof NetworkManager >/dev/null 2>&1 || fail "NetworkManager stopped"
/bin/busybox pidof bluetoothd >/dev/null 2>&1 || fail "bluetoothd stopped"

step personal-wifi-profile
nmcli connection add type wifi con-name Ooonana-WiFi-Smoke ssid Ooonana-WiFi-Smoke >/dev/null ||
  fail "Wi-Fi profile creation"
nmcli connection modify Ooonana-WiFi-Smoke \
  connection.autoconnect yes \
  connection.metered unknown \
  ipv4.method auto \
  ipv6.method auto \
  proxy.method none \
  802-11-wireless.mode infrastructure \
  802-11-wireless.hidden no \
  802-11-wireless.powersave 2 \
  802-11-wireless.cloned-mac-address stable \
  802-11-wireless-security.key-mgmt wpa-psk \
  802-11-wireless-security.psk ooonana-smoke >/dev/null ||
  fail "Wi-Fi profile settings"
wifi_uuid="$(nmcli -g connection.uuid connection show Ooonana-WiFi-Smoke)"
[ -n "$wifi_uuid" ] || fail "Wi-Fi profile UUID"
[ "$(nmcli --show-secrets -g 802-11-wireless-security.psk connection show uuid "$wifi_uuid")" = ooonana-smoke ] ||
  fail "Wi-Fi profile secret persistence"
nmcli connection delete uuid "$wifi_uuid" >/dev/null || fail "Wi-Fi profile cleanup"

step enterprise-wifi-profile
nmcli connection add type wifi con-name Ooonana-EAP-Smoke ssid Ooonana-EAP-Smoke >/dev/null ||
  fail "enterprise Wi-Fi profile creation"
nmcli connection modify Ooonana-EAP-Smoke \
  connection.autoconnect yes \
  connection.metered unknown \
  ipv4.method auto \
  ipv6.method auto \
  proxy.method none \
  802-11-wireless.mode infrastructure \
  802-11-wireless.hidden no \
  802-11-wireless.powersave 2 \
  802-11-wireless.cloned-mac-address stable \
  802-11-wireless-security.key-mgmt wpa-eap \
  802-1x.eap peap \
  802-1x.identity ooonana \
  802-1x.system-ca-certs yes \
  802-1x.phase2-auth mschapv2 \
  802-1x.password ooonana-smoke >/dev/null ||
  fail "enterprise Wi-Fi profile settings"
eap_uuid="$(nmcli -g connection.uuid connection show Ooonana-EAP-Smoke)"
[ -n "$eap_uuid" ] || fail "enterprise Wi-Fi profile UUID"
[ "$(nmcli --show-secrets -g 802-1x.password connection show uuid "$eap_uuid")" = ooonana-smoke ] ||
  fail "enterprise Wi-Fi secret persistence"
nmcli connection delete uuid "$eap_uuid" >/dev/null || fail "enterprise Wi-Fi profile cleanup"

step owe-wifi-profile
nmcli connection add type wifi con-name Ooonana-OWE-Smoke ssid Ooonana-OWE-Smoke >/dev/null ||
  fail "OWE Wi-Fi profile creation"
nmcli connection modify Ooonana-OWE-Smoke \
  802-11-wireless-security.key-mgmt owe >/dev/null ||
  fail "OWE Wi-Fi profile settings"
nmcli connection delete Ooonana-OWE-Smoke >/dev/null || fail "OWE Wi-Fi profile cleanup"

step advanced-wifi-profile
nmcli connection add type wifi con-name Ooonana-Advanced-Smoke ssid Ooonana-Advanced-Smoke >/dev/null ||
  fail "advanced Wi-Fi profile creation"
nmcli connection modify Ooonana-Advanced-Smoke \
  connection.autoconnect yes \
  connection.metered yes \
  ipv4.method manual \
  ipv4.addresses 192.168.50.20/24 \
  ipv4.gateway 192.168.50.1 \
  ipv4.dns "1.1.1.1 8.8.8.8" \
  ipv6.method disabled \
  proxy.method auto \
  proxy.pac-url https://proxy.example.org/proxy.pac \
  802-11-wireless.mode infrastructure \
  802-11-wireless.hidden no \
  802-11-wireless.powersave 2 \
  802-11-wireless.cloned-mac-address random \
  802-11-wireless-security.key-mgmt wpa-psk \
  802-11-wireless-security.psk ooonana-smoke >/dev/null ||
  fail "advanced Wi-Fi profile settings"
nmcli connection delete Ooonana-Advanced-Smoke >/dev/null || fail "advanced Wi-Fi profile cleanup"

step watchdog-recovery
# A live PID belonging to this test shell must not suppress watchdog startup.
printf '%s\n' "$$" >/run/ooonana/service-watchdog.pid
OOONANA_SERVICE_WATCHDOG_INTERVAL=10 ooonana-service-watchdog &
watchdog_pid="$!"
sleep 1
[ "$(cat /run/ooonana/service-watchdog.pid)" = "$watchdog_pid" ] ||
  fail "stale unrelated PID suppressed watchdog startup"
/bin/busybox timeout 3 ooonana-service-watchdog || fail "duplicate watchdog did not exit"
[ "$(cat /run/ooonana/service-watchdog.pid)" = "$watchdog_pid" ] ||
  fail "duplicate watchdog replaced owner metadata"
/bin/busybox killall dbus-daemon NetworkManager bluetoothd >/dev/null 2>&1 || true
i=0
while [ "$i" -lt 45 ]; do
  if /bin/busybox pidof dbus-daemon >/dev/null 2>&1 &&
    dbus-send --system --print-reply \
      --dest=org.freedesktop.DBus / org.freedesktop.DBus.ListNames >/dev/null 2>&1 &&
    /bin/busybox pidof NetworkManager >/dev/null 2>&1 &&
    /bin/busybox pidof bluetoothd >/dev/null 2>&1 &&
    nmcli -t -f STATE general >/dev/null 2>&1 &&
    dbus-send --system --print-reply \
      --dest=org.freedesktop.DBus / org.freedesktop.DBus.GetNameOwner \
      string:org.bluez >/dev/null 2>&1; then
    break
  fi
  sleep 1
  i=$((i + 1))
done
if [ "$i" -ge 45 ]; then
  echo '--- watchdog recovery state ---'
  for daemon in dbus-daemon NetworkManager bluetoothd; do
    printf '%s=' "$daemon"
    /bin/busybox pidof "$daemon" 2>/dev/null || echo missing
  done
  dbus-send --system --print-reply \
    --dest=org.freedesktop.DBus / org.freedesktop.DBus.ListNames 2>&1 || true
  nmcli -t -f STATE general 2>&1 || true
  dbus-send --system --print-reply \
    --dest=org.freedesktop.DBus / org.freedesktop.DBus.GetNameOwner \
    string:org.bluez 2>&1 || true
  fail "service watchdog did not recover D-Bus, NetworkManager, and BlueZ"
fi
stop_watchdog() {
kill "$watchdog_pid" || fail "watchdog stop signal"
i=0
while kill -0 "$watchdog_pid" 2>/dev/null; do
  [ "$(awk '/^State:/ {print $2}' "/proc/$watchdog_pid/status" 2>/dev/null)" != Z ] || break
  [ "$i" -lt 5 ] || fail "watchdog did not exit after TERM"
  sleep 1
  i=$((i + 1))
done
wait "$watchdog_pid" || fail "watchdog stop exit status"
[ ! -e /run/ooonana/service-watchdog.pid ] || fail "watchdog own PID file left after stop"
}
stop_watchdog

step frozen-bluetooth
dbus-send --system --print-reply --reply-timeout=1500 --dest=org.bluez / \
  org.freedesktop.DBus.Peer.Ping >/dev/null || fail "BlueZ endpoint before freeze"
frozen_bt_pid="$(/bin/busybox pidof bluetoothd)"
kill -STOP "$frozen_bt_pid" || fail "freeze guest BlueZ"
/usr/bin/ooonana-service-repair status | grep -qx 'bluetoothd=stopped' ||
  fail "frozen BlueZ incorrectly reported ready"
/usr/bin/ooonana-service-status >/tmp/ooonana-frozen-services.json
python3 -c 'import json; assert json.load(open("/tmp/ooonana-frozen-services.json"))["services"]["bluetooth"]["state"] == "unresponsive"' ||
  fail "health snapshot missed frozen BlueZ"
OOONANA_SERVICE_WATCHDOG_INTERVAL=10 ooonana-service-watchdog &
watchdog_pid="$!"
i=0
while [ "$i" -lt 45 ]; do
  recovered_bt_pid="$(/bin/busybox pidof bluetoothd 2>/dev/null || true)"
  if [ -n "$recovered_bt_pid" ] && [ "$recovered_bt_pid" != "$frozen_bt_pid" ] &&
     dbus-send --system --print-reply --reply-timeout=1500 --dest=org.bluez / \
       org.freedesktop.DBus.Peer.Ping >/dev/null 2>&1; then
    break
  fi
  sleep 1
  i=$((i + 1))
done
[ "$i" -lt 45 ] || fail "watchdog did not recover frozen BlueZ endpoint"
stop_watchdog
echo OOONANA_FROZEN_BLUEZ_RECOVERY_OK

step audio
[ -r /proc/asound/cards ] || fail "ALSA cards file missing"
grep -Eq '^[[:space:]]*[0-9]+[[:space:]]+\[' /proc/asound/cards || fail "Intel HDA card not detected"
aplay -l >/dev/null 2>&1 || fail "ALSA playback device unavailable"

mkdir -p /run/user/1000 /home/ooonana/.config /home/ooonana/.cache
chown -R 1000:1000 /run/user/1000 /home/ooonana
chmod 0700 /run/user/1000
/bin/su -s /bin/sh -c 'HOME=/home/ooonana XDG_RUNTIME_DIR=/run/user/1000 /usr/bin/ooonana-audio-start --restart' ooonana ||
  fail "Ooonana audio start"
/bin/su -s /bin/sh -c 'HOME=/home/ooonana XDG_RUNTIME_DIR=/run/user/1000 pactl info' ooonana >/dev/null ||
  fail "audio server control"
audio_wait=0
while ! /bin/su -s /bin/sh -c \
  'HOME=/home/ooonana XDG_RUNTIME_DIR=/run/user/1000 pactl get-sink-volume @DEFAULT_SINK@' \
  ooonana >/dev/null 2>&1; do
  [ "$audio_wait" -lt 20 ] || fail "audio default sink did not appear"
  audio_wait=$((audio_wait + 1))
  sleep 1
done

step chromium
if [ "$WITHOUT_CHROMIUM" -eq 1 ]; then
  ! command -v chromium >/dev/null 2>&1 && [ ! -e /usr/lib/chromium ] ||
    fail "Chromium payload found in slim ISO"
else
  command -v chromium >/dev/null 2>&1 || fail "missing chromium"
  printf '%s\n' '<!doctype html><title>Ooonana</title><p>chromium-ok</p>' >/tmp/ooonana-chromium-input.html
  chown 1000:1000 /tmp/ooonana-chromium-input.html
  /bin/su -s /bin/sh -c 'HOME=/home/ooonana XDG_RUNTIME_DIR=/run/user/1000 NO_AT_BRIDGE=1 /bin/busybox timeout 90 chromium --headless=new --no-sandbox --no-first-run --disable-default-apps --disable-dev-shm-usage --disable-gpu --disable-notifications --disable-background-networking --disable-features=Vulkan --user-data-dir=/tmp/ooonana-chromium-smoke --dump-dom file:///tmp/ooonana-chromium-input.html' ooonana >/tmp/ooonana-chromium-smoke.html 2>/tmp/ooonana-chromium-smoke.log ||
    fail "Chromium headless launch: $(tail -20 /tmp/ooonana-chromium-smoke.log 2>/dev/null)"
  if ! grep -q 'chromium-ok' /tmp/ooonana-chromium-smoke.html; then
    echo '--- chromium output ---'
    cat /tmp/ooonana-chromium-smoke.html 2>/dev/null || true
    echo '--- chromium log ---'
    tail -100 /tmp/ooonana-chromium-smoke.log 2>/dev/null || true
    fail "Chromium rendered output"
  fi
fi

step desktop-runtime
python3 -c 'import gi; gi.require_version("Gtk", "3.0"); from gi.repository import Gtk; assert Gtk.MAJOR_VERSION == 3' ||
  fail "Python GTK import"
for app in wifi_app.py bluetooth_app.py settings_app.py; do
  python3 "/usr/lib/ooonana/ui/$app" --dry-run >/tmp/"$app".log 2>&1 ||
    fail "$app dry-run: $(tail -20 /tmp/"$app".log 2>/dev/null)"
done
python3 /usr/lib/ooonana/ui/controls_app.py audio --dry-run >/tmp/controls_app.py.log 2>&1 ||
  fail "controls app dry-run: $(tail -20 /tmp/controls_app.py.log 2>/dev/null)"
/usr/bin/ooonana-media-control --dry-run | grep -q OOONANA_MEDIA_CONTROL_OK ||
  fail "media controller dry-run"
i3 -C -c /etc/i3/config >/tmp/ooonana-i3-check.log 2>&1 ||
  fail "i3 config: $(tail -40 /tmp/ooonana-i3-check.log 2>/dev/null)"
rofi -version >/dev/null 2>&1 || fail "rofi dynamic libraries"
polybar --version >/dev/null 2>&1 || fail "polybar dynamic libraries"
alacritty --version >/dev/null 2>&1 || fail "alacritty dynamic libraries"
xterm -version >/dev/null 2>&1 || fail "xterm dynamic libraries"
loader=/lib/ld-musl-x86_64.so.1
[ -x "$loader" ] || fail "musl dynamic loader missing"
Xorg -version >/tmp/ooonana-xorg-version.log 2>&1 ||
  fail "Xorg runtime: $(tail -40 /tmp/ooonana-xorg-version.log)"
for binary in /usr/bin/Xorg /usr/bin/i3 /usr/bin/rofi /usr/bin/polybar \
  /usr/bin/alacritty /usr/bin/xterm /usr/bin/nemo /usr/bin/chromium; do
  if [ "$binary" = /usr/bin/chromium ] && [ "$WITHOUT_CHROMIUM" -eq 1 ]; then
    continue
  fi
  magic="$(/bin/busybox od -An -tx1 -N4 "$binary" 2>/dev/null | tr -d ' \n')"
  [ "$magic" = 7f454c46 ] || continue
  "$loader" --list "$binary" >/tmp/ooonana-loader.log 2>&1 ||
    fail "dynamic libraries for $binary: $(tail -40 /tmp/ooonana-loader.log)"
  if grep -Eq 'not found|Error loading|Error relocating' /tmp/ooonana-loader.log; then
    fail "dynamic libraries for $binary: $(tail -40 /tmp/ooonana-loader.log)"
  fi
done

step privilege-and-power
doas_result="$(/bin/su -s /bin/sh -c '/usr/bin/doas /usr/bin/id -u' ooonana)"
[ "$doas_result" = 0 ] || fail "doas elevation"
sudo_result="$(/bin/su -s /bin/sh -c '/usr/bin/sudo /usr/bin/id -u' ooonana)"
[ "$sudo_result" = 0 ] || fail "sudo elevation"
admin_result="$(/bin/su -s /bin/sh -c '/usr/bin/ooonana-run-admin /usr/bin/id -u' ooonana)"
[ "$admin_result" = 0 ] || fail "admin helper elevation"

[ "$(OOONANA_POWER_ACTION=Cancel /usr/bin/ooonana-power-menu --dry-run)" = OOONANA_POWER_MENU_OK ] ||
  fail "power menu"
/usr/bin/bunana --help | grep -q -- '--shutdown' || fail "bunana help"
echo OOONANA_SERVICE_SMOKE_OK
echo OOONANA_BUNANA_SHUTDOWN_BEGIN
/usr/bin/bunana --shutdown || fail "bunana shutdown request failed"
# Poweroff requests return before init finishes. Init terminates this once-action;
# host checks cleanup completion and actual power-down, not process nonreturn.
shutdown_wait=0
while [ "$shutdown_wait" -lt 30 ]; do
  sleep 1
  shutdown_wait=$((shutdown_wait + 1))
done
fail "bunana shutdown timed out"
SMOKE
} >"$WORK/patch/ooonana-service-smoke"
chmod 0755 "$WORK/patch/ooonana-service-smoke"

echo "[qemu-service] preparing smoke initramfs"
(
  cd "$WORK/patch"
  find . -print0 | cpio --null -o -H newc 2>/dev/null | gzip -9 >"$WORK/patch.cpio.gz"
)
cat "$WORK/live-initramfs.cpio.gz" "$WORK/patch.cpio.gz" >"$WORK/smoke-initramfs.cpio.gz"

set +e
: >"$WORK/qemu.log"
echo "[qemu-service] booting QEMU (timeout=${QEMU_TIMEOUT}s accel=${QEMU_ACCEL} memory=${QEMU_MEMORY}MiB)"
timeout "$QEMU_TIMEOUT" qemu-system-x86_64 \
  -accel "$QEMU_ACCEL" -machine q35 -m "$QEMU_MEMORY" -smp 2 \
  -kernel "$WORK/vmlinuz" -initrd "$WORK/smoke-initramfs.cpio.gz" \
  -append 'console=ttyS0 loglevel=4 ooonana.live=1' \
  -cdrom "$ISO" -nic user,model=e1000e \
  -audiodev none,id=ooonana-audio \
  -device intel-hda -device hda-duplex,audiodev=ooonana-audio \
  -display none -serial stdio -monitor none -no-reboot >"$WORK/qemu.log" 2>&1 &
QEMU_PID=$!
last_progress=""
while kill -0 "$QEMU_PID" 2>/dev/null; do
  current_progress="$(grep -E 'OOONANA_SERVICE_SMOKE_(BEGIN|STEP|OK|FAIL)|OOONANA_BUNANA_SHUTDOWN_BEGIN' "$WORK/qemu.log" 2>/dev/null | tail -n 1 || true)"
  if [ -n "$current_progress" ] && [ "$current_progress" != "$last_progress" ]; then
    printf '[qemu-service] %s\n' "$current_progress"
    last_progress="$current_progress"
  fi
  sleep 2
done
wait "$QEMU_PID"
qemu_rc=$?
QEMU_PID=""
set -e

cat "$WORK/qemu.log"
assert_service_smoke_result "$WORK/qemu.log" "$qemu_rc"
echo "ok qemu-service-smoke"
