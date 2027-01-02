#!/usr/bin/env bash
# Release images leave /dev/console on the laptop. For a headless firmware
# check, ask the ISO's own GRUB to run the live entry with serial last.
# Only GRUB's in-memory commands change. The ISO stays read-only.
firmware_probe_commands() {
  local linux initrd
  linux='linux /boot/vmlinuz console=ttyS0 console=tty0 loglevel=6 panic=1 rdinit=/init ooonana.live=1 ooonana.edition=full-i3 ooonana.live.boot_uuid=$ooonana_boot_uuid'
  initrd='initrd /boot/live-initramfs.cpio.gz'
  # Fail closed on changed menu layouts. Never feed arbitrary ISO text to
  # the console, and keep GRUB's run-time boot-device UUID expansion.
  awk -v kernel="$linux" -v ramdisk="$initrd" '
    /^set default=/ { default_live = ($0 == "set default=0") }
    /^menuentry / {
      if (++entries == 1) {
        if ($0 != "menuentry \047Try Ooonana\047 --class=ooonana-live {") exit 1
        if (getline <= 0 || $0 != "  " kernel) exit 1
        if (getline <= 0 || $0 != "  " ramdisk) exit 1
        if (getline <= 0 || $0 != "}") exit 1
        matched = 1
      }
    }
    END { if (!default_live || !matched) exit 1 }
  ' "$1" || return 1
  printf '%s\r%s\rboot\r' "${linux/console=ttyS0 console=tty0/console=tty0 console=ttyS0}" "$initrd"
}

firmware_probe_kernel() {
  grep -aEq 'Kernel command line: .*console=tty0 console=ttyS0 .*ooonana\.live=1 .*ooonana\.live\.boot_uuid=[[:alnum:]-]+' "$1"
}

firmware_probe_ready() {
  firmware_probe_kernel "$1" && grep -aFq 'Ooonana full i3 rootfs' "$1"
}

firmware_probe_target() {
  case "$1" in
    menu) echo 'the GRUB live menu' ;;
    prompt) echo 'the GRUB command prompt' ;;
    kernel) echo 'the live kernel on the serial console' ;;
    *) echo 'the Ooonana rootfs startup message' ;;
  esac
}

# The caller owns phase, probe_commands and the private serial pipe. Send
# input only at the GRUB menu and prompt, never to a running guest OS.
firmware_probe_step() {
  local log="$1" fd="$2"
  case "$phase" in
    menu|prompt)
      if grep -aq 'Kernel command line:' "$log"; then
        tail -20 "$log" >&2
        return 1
      fi
      if [[ "$phase" == menu ]] && grep -aq 'Try Ooonana' "$log"; then
        printf 'c' >&"$fd" || return 1
        phase=prompt
      elif [[ "$phase" == prompt ]] && grep -aq 'grub>' "$log"; then
        printf '%s' "$probe_commands" >&"$fd" || return 1
        phase=kernel
        printf '[verify] GRUB live entry selected with serial console priority\n'
      fi
      ;;
    kernel)
      if firmware_probe_kernel "$log"; then
        phase=rootfs
        printf '[verify] Live kernel started, waiting for rootfs\n'
      fi
      ;;
    rootfs)
      if firmware_probe_ready "$log"; then phase=ready; fi
      ;;
  esac
}
