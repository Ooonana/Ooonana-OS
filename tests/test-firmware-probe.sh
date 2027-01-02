#!/usr/bin/env bash
# Replay serial traffic through the release loop. No VM, devices or ISO build.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
source "$root/scripts/lib/verification-media.sh"
source "$root/scripts/lib/firmware-probe.sh"
WORK="$(mktemp -d)"
trap 'rm -rf -- "$WORK"' EXIT
cat >"$WORK/grub.cfg" <<'CFG'
terminal_input console serial
set default=0
menuentry 'Try Ooonana' --class=ooonana-live {
  linux /boot/vmlinuz console=ttyS0 console=tty0 loglevel=6 panic=1 rdinit=/init ooonana.live=1 ooonana.edition=full-i3 ooonana.live.boot_uuid=$ooonana_boot_uuid
  initrd /boot/live-initramfs.cpio.gz
}
CFG
probe_commands="$(firmware_probe_commands "$WORK/grub.cfg")"
for edit in 's/default=0/default=1/' 's|/boot/vmlinuz|/boot/other|' 's/ooonana.live=1/ooonana.install=1/' 's/ initrd/ wrong/'; do
  sed "$edit" "$WORK/grub.cfg" >"$WORK/changed"
  if firmware_probe_commands "$WORK/changed"; then echo "Accepted unexpected entry: $edit"; exit 1; fi
done
QEMU_ACCEL=fixture BOOT_MEMORY=128 VERIFY_ISO=dummy
die() { echo "FAIL: $*" >&2; exit 1; }
# Use the production function with a short fixture deadline.
eval "$(sed -n '/^boot_check() {$/,/^}$/p' "$root/scripts/rebuild-full-i3-release.sh" | sed 's/SECONDS + 300/SECONDS + 5/')"
qemu-system-x86_64() {
  local key kernel initrd action
  printf '\033[5;3H*Try Ooonana   \033[5;78H\n'
  IFS= read -r -t 3 -N 1 key && [[ "$key" = c ]] || exit 20
  printf '\033[1;1Hgrub> '
  IFS= read -r -t 3 -d $'\r' kernel || exit 21
  IFS= read -r -t 3 -d $'\r' initrd || exit 22
  IFS= read -r -t 3 -d $'\r' action || exit 23
  [[ "$kernel" == 'linux /boot/vmlinuz console=tty0 console=ttyS0 loglevel=6 '* ]] || exit 24
  [[ "$kernel" == *'ooonana.live.boot_uuid=$ooonana_boot_uuid' ]] || exit 25
  [[ "$initrd" == 'initrd /boot/live-initramfs.cpio.gz' && "$action" == boot ]] || exit 26
  echo
  echo '[    0.026423] Kernel command line: BOOT_IMAGE=/boot/vmlinuz console=tty0 console=ttyS0 loglevel=6 panic=1 rdinit=/init ooonana.live=1 ooonana.edition=full-i3 ooonana.live.boot_uuid=2027-01-01-13-27-37-00'
  case "$scenario" in
    early) exit 0 ;;
    stall) trap 'exit 0' TERM; while true; do sleep 0.1; done ;;
    fault) echo 'Kernel panic' ;;
  esac
  printf 'Ooonana full i3 rootfs\r\n'
}
for scenario in bios uefi early fault stall; do
  (boot_check "$scenario") >"$WORK/$scenario.out" 2>&1 && rc=0 || rc=$?
  case "$scenario" in
    bios|uefi) [[ "$rc" == 0 ]] && grep -q "PASS: $scenario boot" "$WORK/$scenario.out" ;;
    early) [[ "$rc" != 0 ]] && grep -q 'exited (status 0) before' "$WORK/$scenario.out" ;;
    fault) [[ "$rc" != 0 ]] && grep -q 'guest storage/memory/kernel failure' "$WORK/$scenario.out" ;;
    stall) [[ "$rc" != 0 ]] && grep -q 'timed out .*rootfs startup' "$WORK/$scenario.out" ;;
  esac || { cat "$WORK/$scenario.out"; exit 1; }
done
printf 'ok release firmware serial checks\n'
