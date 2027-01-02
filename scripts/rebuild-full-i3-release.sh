#!/usr/bin/env bash
set -euo pipefail

ROOT="$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)"
# shellcheck source=lib/f-build-budget.sh
source "$ROOT/scripts/lib/f-build-budget.sh"
# shellcheck source=lib/verification-media.sh
source "$ROOT/scripts/lib/verification-media.sh"
source "$ROOT/scripts/lib/firmware-probe.sh"
BUILD_DIR="${OOONANA_BUILD_DIR:-$OOONANA_STORAGE_ROOT/build}"
REPO_OVERRIDE="${OOONANA_RELEASE_REPO:-}"
RELEASE_DIR="${OOONANA_RELEASE_DIR:-$OOONANA_STORAGE_ROOT/release-current}"
STAGE_DIR="${OOONANA_STAGE_DIR:-/var/tmp/ooonana-release-stage}"
KERNEL_WORK_DIR="${OOONANA_KERNEL_WORK_DIR:-/var/tmp/ooonana-kernel-work}"
KERNEL_SOURCE_VERSION="${OOONANA_KERNEL_SOURCE_VERSION:-6.18.66}"
KERNEL_JOBS="${OOONANA_RELEASE_KERNEL_JOBS:-${OOONANA_KERNEL_JOBS:-2}}"
AUTO_REBUILD_KERNEL="${OOONANA_AUTO_REBUILD_KERNEL:-1}"
RUN_BOOT_MATRIX=1
ISO_NAME=ooonana-full-i3.iso
browser_options=()
PREFLIGHT_ONLY=0
RESUME_AFTER_ROOTFS=0
RESUME_AFTER_ISO=0
REPLACE_CHECKPOINT=0
VERIFY_IN_RAM=0
VERIFY_DISK_DIR=''
BOOT_MEMORY=2048
BUILD_MIN_FREE_KB=$((8 * 1024 * 1024))
STAGE_MIN_FREE_KB=$((20 * 1024 * 1024))
KERNEL_MIN_FREE_KB=$((20 * 1024 * 1024))

usage() {
  cat <<'USAGE'
Build, verify, and promote the Ooonana full i3 ISO.

Usage:
  scripts/rebuild-full-i3-release.sh [options]

Options:
  --build-dir PATH       Build/cache directory
  --repo PATH            Signed repository (default: matching Core version, then full-i3-repo)
  --release-dir PATH     Release output directory
  --without-chromium    Build ooonana-full-i3-slim.iso; default includes Chromium
  --skip-boot-matrix     Skip direct BIOS and UEFI QEMU boots
  --preflight-only       Verify inputs and source without building
  --resume-after-rootfs  Reuse completed scratch and full rootfs
  --resume-after-iso     Reuse completed .iso.new and continue verification
  --replace-checkpoint   Discard a pending ISO and start a new build
  --verify-in-ram        Mirror verification media in guarded nonswappable RAM
  --verify-on-disk PATH  Temporary ISO copy (WSL default: Windows temp on C:)
  -h, --help             Show help

Environment:
  OOONANA_STORAGE_ROOT=PATH     SSD workspace root (WSL default /mnt/c/Ooonana/ooonana-os)
  OOONANA_AUTO_REBUILD_KERNEL=0  Refuse stale kernel cache instead of rebuilding
  OOONANA_KERNEL_WORK_DIR=PATH   Native Linux kernel source/build cache
  OOONANA_KERNEL_SOURCE_VERSION  Kernel source version (default: 6.18.66)
  OOONANA_RELEASE_KERNEL_JOBS=N  Kernel compile jobs (default: 2)
  OOONANA_RELEASE_REPO=PATH      Separate candidate repository; --repo takes priority
USAGE
}

die() {
  printf 'FAIL: %s\n' "$*" >&2
  exit 1
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --build-dir) BUILD_DIR="$2"; shift 2 ;;
    --repo) REPO_OVERRIDE="$2"; shift 2 ;;
    --release-dir) RELEASE_DIR="$2"; shift 2 ;;
    --without-chromium) ISO_NAME=ooonana-full-i3-slim.iso; browser_options=(--without-chromium); shift ;;
    --skip-boot-matrix) RUN_BOOT_MATRIX=0; shift ;;
    --preflight-only) PREFLIGHT_ONLY=1; shift ;;
    --resume-after-rootfs) RESUME_AFTER_ROOTFS=1; shift ;;
    --resume-after-iso) RESUME_AFTER_ISO=1; shift ;;
    --replace-checkpoint) REPLACE_CHECKPOINT=1; shift ;;
    --verify-in-ram) VERIFY_IN_RAM=1; shift ;;
    --verify-on-disk) [[ $# -ge 2 && -n "$2" ]] || die "--verify-on-disk requires a directory"; VERIFY_DISK_DIR="$2"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) die "unknown option: $1" ;;
  esac
done

(( RESUME_AFTER_ROOTFS + RESUME_AFTER_ISO + REPLACE_CHECKPOINT <= 1 )) ||
  die 'choose one resume or replacement option'
[[ "$VERIFY_IN_RAM" -eq 0 || -z "$VERIFY_DISK_DIR" ]] || die "choose RAM or disk verification, not both"

[[ "${EUID:-$(id -u)}" -eq 0 ]] || die "run as root"
case "$AUTO_REBUILD_KERNEL" in
  0|1) ;;
  *) die "OOONANA_AUTO_REBUILD_KERNEL must be 0 or 1" ;;
esac
[[ "$KERNEL_JOBS" =~ ^[1-9][0-9]*$ ]] ||
  die "OOONANA_RELEASE_KERNEL_JOBS must be a positive integer"
[[ "$KERNEL_SOURCE_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+[-._+a-zA-Z0-9]*$ ]] || die 'invalid Linux source version'

# Explicit native Linux paths are still supported outside the WSL launcher.
for directory in "$BUILD_DIR" "$RELEASE_DIR"; do
  if [[ "$directory" == "$OOONANA_STORAGE_ROOT/"* ]]; then
    check_storage_root
    [[ "$(realpath -m "$directory")" == "$directory" ]] || die "unexpected storage link: $directory"
  fi
done

for command_name in awk cmp cp dd df du find findmnt mount mountpoint flock grep install mv python3 qemu-system-x86_64 realpath sha256sum sort stat sync tee timeout xargs; do
  command -v "$command_name" >/dev/null 2>&1 || die "missing command: $command_name"
done

if [[ -n "${OOONANA_STAGE_BACKING_IMAGE:-}" && "$VERIFY_IN_RAM" -eq 0 && -z "$VERIFY_DISK_DIR" ]]; then
  VERIFY_DISK_DIR="$(wsl_default_verification_dir)" ||
    die "cannot use Windows temp on C:; specify --verify-on-disk PATH or --verify-in-ram"
  printf '[verify] QEMU will use a temporary C: disk mirror\n'
fi

mkdir -p /var/lock
exec 9>/var/lock/ooonana-full-i3-release.lock
flock -n 9 || die "another Ooonana full-i3 release build is already running"

STAGE_DIR="$(realpath -m "$STAGE_DIR")"
[[ "$STAGE_DIR" == /var/tmp/ooonana-* ]] ||
  die "unsafe stage directory: $STAGE_DIR"

check_stage_space() {
  local stage_available_kb stage_used_kb=0 stage_mounts
  # Never count or remove an attached installer filesystem as reclaimable scratch.
  stage_mounts="$(findmnt -rn -o TARGET)" || die "cannot inspect stage mounts"
  if printf '%s\n' "$stage_mounts" | awk -v stage="$STAGE_DIR" \
      '$0 == stage || index($0, stage "/") == 1 {found=1} END {exit !found}'; then
    die "stage contains mounted filesystems: $STAGE_DIR"
  fi
  stage_available_kb="$(df -Pk "$(dirname "$STAGE_DIR")" | awk 'NR == 2 {print $4}')"
  [[ "$stage_available_kb" =~ ^[0-9]+$ ]] || die "cannot read stage disk space"
  if [[ -d "$STAGE_DIR" ]]; then
    stage_used_kb="$(du -skx "$STAGE_DIR" | awk '{print $1}')"
  fi
  [[ "$stage_used_kb" =~ ^[0-9]+$ ]] || die "cannot read existing stage allocation"
  # Fresh builds reclaim this directory; resumes already own its allocated bytes.
  (( stage_available_kb + stage_used_kb >= STAGE_MIN_FREE_KB )) ||
    die "need at least 20 GiB free for stage (including reusable scratch): $STAGE_DIR"
}

KERNEL_CACHE_DIR="$BUILD_DIR/ooonana-kernel-$KERNEL_SOURCE_VERSION"
if [[ ! -e "$KERNEL_CACHE_DIR" && -s "$BUILD_DIR/ooonana-kernel/kernel.env" ]] &&
   grep -Fxq "OOONANA_KERNEL_VERSION=$KERNEL_SOURCE_VERSION" "$BUILD_DIR/ooonana-kernel/kernel.env"; then
  KERNEL_CACHE_DIR="$BUILD_DIR/ooonana-kernel"
fi
KERNEL="$KERNEL_CACHE_DIR/vmlinuz-ooonana"
KERNEL_CONFIG="$KERNEL_CACHE_DIR/config-ooonana"
KERNEL_FRAGMENT="$ROOT/configs/kernel/ooonana-minimal-x86_64.fragment"
KERNEL_CACHE_ERROR=""
REPO="${REPO_OVERRIDE:-$BUILD_DIR/full-i3-repo}"
source_core_version="$("$ROOT/packages/ooonana/usr/bin/ooonana" version | awk '{print $2}')"
if [[ -z "$REPO_OVERRIDE" && -d "$BUILD_DIR/full-i3-repo-$source_core_version-signed" ]]; then
  REPO="$BUILD_DIR/full-i3-repo-$source_core_version-signed"
fi
if [[ -f "$REPO/CURRENT" ]]; then
  IFS= read -r repo_generation <"$REPO/CURRENT"
  repo_generation="$(printf '%s' "$repo_generation" | tr -d '\r')"
  [[ "$repo_generation" =~ ^[0-9a-f]{64}$ ]] || die "invalid repository generation"
  REPO="$REPO/generations/$repo_generation"
fi
NEW_ISO="$RELEASE_DIR/$ISO_NAME.new"
ISO="$RELEASE_DIR/$ISO_NAME"
STAGED_ISO="$STAGE_DIR/$ISO_NAME.new"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/ooonana-release-check.XXXXXX")"
VERIFY_ISO="$STAGED_ISO"
OVMF_VARS=""
QEMU_PID=""
QEMU_ACCEL="${OOONANA_QEMU_ACCEL:-}"
if [[ -z "$QEMU_ACCEL" ]]; then
  if [[ -c /dev/kvm && -r /dev/kvm && -w /dev/kvm ]]; then
    QEMU_ACCEL=kvm
  else
    QEMU_ACCEL=tcg,thread=multi
  fi
fi

cleanup() {
  if [[ -n "$QEMU_PID" ]] && kill -0 "$QEMU_PID" 2>/dev/null; then
    kill "$QEMU_PID" 2>/dev/null || true
    wait "$QEMU_PID" 2>/dev/null || true
  fi
  [[ -n "$OVMF_VARS" ]] && rm -f "$OVMF_VARS"
  cleanup_ram_media || return 1
  cleanup_disk_media || return 1
  rm -rf "$WORK"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

kernel_cache_matches_fragment() {
  local kernel_option cached_version manifest field record digest target
  KERNEL_CACHE_ERROR=""

  if [[ ! -s "$KERNEL" ]]; then
    KERNEL_CACHE_ERROR="missing cached kernel: $KERNEL"
    return 1
  fi
  if [[ ! -s "$KERNEL_CONFIG" ]]; then
    KERNEL_CACHE_ERROR="cached kernel has no resolved config: $KERNEL_CONFIG"
    return 1
  fi
  manifest="$(dirname "$KERNEL")/kernel.env"
  cached_version="$(awk -F= '$1 == "OOONANA_KERNEL_VERSION" { print $2 }' "$manifest" 2>/dev/null || true)"
  if [[ "$cached_version" != "$KERNEL_SOURCE_VERSION" ]]; then
    KERNEL_CACHE_ERROR="cached kernel version unknown or differs from requested $KERNEL_SOURCE_VERSION"
    return 1
  fi
  for field in CONFIG_SHA256 SHA256; do
    record="$(awk -F= -v key="OOONANA_KERNEL_$field" '$1 == key { print }' "$manifest")" || return 1
    # Older verified build outputs may predate the image checksum field.
    [[ -n "$record" ]] || continue
    digest="${record#*=}"
    target="$KERNEL"
    [[ "$field" != CONFIG_SHA256 ]] || target="$KERNEL_CONFIG"
    if [[ ! "$digest" =~ ^[0-9a-f]{64}$ ]] ||
       ! printf '%s  %s\n' "$digest" "$target" | sha256sum -c - >/dev/null 2>&1; then
      KERNEL_CACHE_ERROR="cached kernel checksum mismatch: $target"
      return 1
    fi
  done
  while IFS= read -r kernel_option; do
    [[ -n "$kernel_option" ]] || continue
    if ! grep -Fqx "$kernel_option" "$KERNEL_CONFIG"; then
      KERNEL_CACHE_ERROR="cached kernel differs from requested option: $kernel_option"
      return 1
    fi
  done < <(grep -E '^(CONFIG_[A-Z0-9_]+=.*|# CONFIG_[A-Z0-9_]+ is not set)$' "$KERNEL_FRAGMENT")
  return 0
}

refresh_cached_kernel() {
  local built_dir="$KERNEL_WORK_DIR/ooonana-kernel"
  local available_kb
  local command_name

  printf '[kernel] %s\n' "$KERNEL_CACHE_ERROR"
  printf '[kernel] rebuilding Linux %s with current Ooonana config (%s jobs)\n' \
    "$KERNEL_SOURCE_VERSION" "$KERNEL_JOBS"
  for command_name in bc bison flex gcc make openssl perl; do
    command -v "$command_name" >/dev/null 2>&1 ||
      die "kernel rebuild needs command: $command_name"
  done
  mkdir -p "$KERNEL_WORK_DIR"
  available_kb="$(df -Pk "$KERNEL_WORK_DIR" | awk 'NR == 2 { print $4 }')"
  [[ "$available_kb" =~ ^[0-9]+$ ]] || die "cannot read kernel work disk space"
  (( available_kb >= KERNEL_MIN_FREE_KB )) ||
    die "need at least 20 GiB free for kernel work: $KERNEL_WORK_DIR"

  fetch_args=(--work-dir "$KERNEL_WORK_DIR" --version "$KERNEL_SOURCE_VERSION" --force)
  if [[ -s "$BUILD_DIR/linux-$KERNEL_SOURCE_VERSION.tar.xz" ]]; then
    fetch_args+=(--tarball "$BUILD_DIR/linux-$KERNEL_SOURCE_VERSION.tar.xz")
  fi
  bash "$ROOT/scripts/fetch-kernel-source.sh" "${fetch_args[@]}"
  bash "$ROOT/scripts/build-kernel.sh" \
    --work-dir "$KERNEL_WORK_DIR" \
    --config-fragment "$KERNEL_FRAGMENT" \
    --jobs "$KERNEL_JOBS" \
    --force

  [[ -s "$built_dir/vmlinuz-ooonana" ]] ||
    die "kernel rebuild did not produce: $built_dir/vmlinuz-ooonana"
  [[ -s "$built_dir/config-ooonana" ]] ||
    die "kernel rebuild did not produce: $built_dir/config-ooonana"
  mkdir -p "$(dirname "$KERNEL")"
  install -m 0644 "$built_dir/vmlinuz-ooonana" "$KERNEL"
  install -m 0644 "$built_dir/config-ooonana" "$KERNEL_CONFIG"
  install -m 0644 "$built_dir/kernel.env" "$(dirname "$KERNEL")/kernel.env"
  sync

  kernel_cache_matches_fragment ||
    die "rebuilt kernel cache is incompatible: $KERNEL_CACHE_ERROR"
  printf '[kernel] cache refreshed: %s\n' "$KERNEL"
}

release_input_fingerprint() {
  # v2 uses relative source paths and fixed input order, independent of SSD
  # location. v1 remains readable at its original location.
  local format="${1:-v2}" root="$ROOT" file
  {
    printf 'iso-name=%s\n' "$ISO_NAME"
    if [[ -n "${OOONANA_PERSONAL_CURSOR_DIR:-}" ]]; then
      if [[ "$format" == v2 ]]; then
        (cd "$OOONANA_PERSONAL_CURSOR_DIR" && find . -type f -print0 | LC_ALL=C sort -z | xargs -0 -r sha256sum) || return 1
      else
        find "$OOONANA_PERSONAL_CURSOR_DIR" -type f -print0 | sort -z | xargs -0 sha256sum || return 1
      fi
      local cursor_size="${OOONANA_PERSONAL_CURSOR_SIZE:-}"
      if [[ -z "$cursor_size" && -f "$OOONANA_PERSONAL_CURSOR_DIR/cursor-size" ]]; then
        IFS= read -r cursor_size <"$OOONANA_PERSONAL_CURSOR_DIR/cursor-size" || true
      fi
      printf 'personal-cursor-size=%s\n' "${cursor_size:-32}"
    fi
    if [[ "$format" == v2 ]]; then
      printf 'source-v2\n'
      root=.
    fi
    (
      cd "$ROOT" || exit 1
      if [[ "$format" == v2 ]]; then export LC_ALL=C; fi
      find \
        "$root/branding" \
        "$root/packages/ooonana" \
        "$root/configs/packages/full-i3.list" \
        "$root/scripts/check-release-repo.py" \
        "$root/scripts/build-scratch-rootfs.sh" \
        "$root/scripts/build-scratch-initramfs.sh" \
        "$root/scripts/build-full-i3-rootfs.sh" \
        "$root/scripts/build-full-i3-live-initramfs.sh" \
        "$root/scripts/lib/live-boot-storage.sh" \
        "$root/scripts/lib/live-persistence-file.sh" \
        "$root/scripts/lib/live-shutdown.sh" \
        "$root/scripts/build-full-i3-disk.sh" \
        "$root/scripts/build-full-i3-iso.sh" \
        "$root/scripts/install-intel-wireless-firmware.sh" \
        -type d -name __pycache__ -prune -o \
        -type f ! -name '*.pyc' ! -name '*.pyo' -print0 |
        sort -z | xargs -0 sha256sum
    ) || return 1
    if [[ "$format" == v2 ]]; then
      for file in "$KERNEL" "$KERNEL_CONFIG" "$REPO/SHA256SUMS" "$REPO/i3.pkg"; do
        sha256sum <"$file" || return 1
      done
    else
      sha256sum "$KERNEL" "$KERNEL_CONFIG" "$REPO/SHA256SUMS" "$REPO/i3.pkg"
    fi
  } | sha256sum | awk '{ print $1 }'
}

release_inputs_match() {
  local expected="$1" digest
  [[ "$expected" =~ ^[0-9a-f]{64}$ ]] || return 1
  digest="$(release_input_fingerprint)" || return 1
  [[ "$digest" == "$expected" ]] && return 0
  digest="$(release_input_fingerprint v1)" || return 1
  [[ "$digest" == "$expected" ]]
}

verify_iso_resume_inputs() {
  local expected
  printf '[resume] Comparing the saved build inputs with the current source\n'
  kernel_cache_matches_fragment || die "ISO resume kernel cache/config differs from requested inputs"
  [[ -s "$STAGE_DIR/.release-inputs.sha256" &&
     -f "$STAGE_DIR/.ooonana-rootfs-complete" ]] ||
    die "ISO resume lacks completed build provenance; rerun without resume"
  expected="$(<"$STAGE_DIR/.release-inputs.sha256")"
  release_inputs_match "$expected" ||
    die "ISO resume inputs changed; rerun without resume or select original signed generation"
}

guard_pending_iso() {
  # A fresh run removes the entire stage, including the other ISO variant.
  if (( ! PREFLIGHT_ONLY && ! RESUME_AFTER_ISO && ! REPLACE_CHECKPOINT )); then
    if [[ -e "$STAGE_DIR/ooonana-full-i3.iso.new" || -e "$STAGE_DIR/ooonana-full-i3-slim.iso.new" || -e "$NEW_ISO" ]]; then
      die 'Pending ISO preserved. Use --resume-after-iso or explicitly --replace-checkpoint for a fresh build.'
    fi
  fi
}

verify_pending_iso() {
  # Pre-migration checkpoints may predate the image digest.
  local pending_sha
  if [[ -e "$STAGE_DIR/.release-iso.sha256" ]]; then
    printf '[resume] Checking the saved ISO checksum\n'
    pending_sha="$(<"$STAGE_DIR/.release-iso.sha256")"
    [[ "$pending_sha" =~ ^[0-9a-f]{64}$ ]] || die 'malformed pending ISO checksum'
    printf '%s  %s\n' "$pending_sha" "$VERIFY_ISO" | sha256sum -c - >/dev/null ||
      die 'pending ISO checksum mismatch'
    printf '[resume] Verified pending ISO SHA-256 %s\n' "$pending_sha"
  fi
}

mkdir -p "$BUILD_DIR" "$RELEASE_DIR"
guard_pending_iso
check_build_budget || die "insufficient Windows backing capacity"
if [[ "$RESUME_AFTER_ISO" -eq 0 ]]; then
  kernel_refresh_needed=0
  if ! kernel_cache_matches_fragment; then
    kernel_refresh_needed=1
    if [[ "$PREFLIGHT_ONLY" -eq 1 ]]; then
      die "$KERNEL_CACHE_ERROR; normal release run rebuilds automatically"
    fi
    [[ "$AUTO_REBUILD_KERNEL" -eq 1 ]] ||
      die "$KERNEL_CACHE_ERROR; automatic kernel rebuild is disabled"
  fi
  [[ -s "$REPO/index.tsv" ]] || die "missing package index: $REPO/index.tsv"
  [[ -s "$REPO/i3.pkg" ]] || die "package repo missing i3.pkg"
  [[ -s "$REPO/SHA256SUMS" ]] || die "missing package checksums: $REPO/SHA256SUMS"
  [[ -s "$REPO/dbus-daemon-launch-helper.pkg" ]] ||
    die "package repo missing dbus-daemon-launch-helper; rerun import-i3-package-set.sh"
  i3_deps="$(awk -F'"' '$1 == "OOONANA_PKG_DEPS=" { print $2; exit }' "$REPO/i3.pkg")"
  case " $i3_deps " in
    *' dbus-daemon-launch-helper '*) ;;
    *) die "stale i3.pkg dependency bundle; run import-i3-package-set.sh --metadata-only" ;;
  esac
  printf '[verify] Checking signed packages and desktop dependencies\n'
  python3 "$ROOT/scripts/check-release-repo.py" --repo "$REPO" \
    --profile "$ROOT/configs/packages/full-i3.list" --core-version "$source_core_version" --require-native-controls \
    "${browser_options[@]}" \
    --public-key "$ROOT/packages/ooonana/etc/ooonana/trusted-keys/repository-20261002.pub"

  FIRMWARE_SCRIPT="$ROOT/scripts/install-intel-wireless-firmware.sh"
  FIRMWARE_VERSION="$(awk -F'"' '/^VERSION=/{ print $2; exit }' "$FIRMWARE_SCRIPT")"
  FIRMWARE_SHA256="$(awk -F'"' '/^SHA256=/{ print $2; exit }' "$FIRMWARE_SCRIPT")"
  FIRMWARE_APK="$BUILD_DIR/firmware-cache/linux-firmware-intel-$FIRMWARE_VERSION.apk"
  [[ -s "$FIRMWARE_APK" ]] || die "missing cached Intel wireless firmware: $FIRMWARE_APK"
  printf '%s  %s\n' "$FIRMWARE_SHA256" "$FIRMWARE_APK" | sha256sum -c - >/dev/null

  available_kb="$(df -Pk "$BUILD_DIR" | awk 'NR == 2 { print $4 }')"
  [[ "$available_kb" =~ ^[0-9]+$ ]] || die "cannot read build disk space"
  (( available_kb >= BUILD_MIN_FREE_KB )) || die "need at least 8 GiB free in $BUILD_DIR"
  check_stage_space
  if [[ "$kernel_refresh_needed" -eq 1 ]]; then
    refresh_cached_kernel
    # Kernel and rootfs may share SSD-backed scratch; don't overcommit after compile.
    check_stage_space
  fi
else
  check_stage_space
  verify_iso_resume_inputs
  printf '[verify] Checking signed packages and desktop dependencies\n'
  python3 "$ROOT/scripts/check-release-repo.py" --repo "$REPO" \
    --profile "$ROOT/configs/packages/full-i3.list" --core-version "$source_core_version" --require-native-controls \
    "${browser_options[@]}" \
    --public-key "$ROOT/packages/ooonana/etc/ooonana/trusted-keys/repository-20261002.pub"
  if [[ -s "$STAGED_ISO" ]]; then
    VERIFY_ISO="$STAGED_ISO"
  elif [[ -s "$NEW_ISO" ]]; then
    VERIFY_ISO="$NEW_ISO"
  else
    die "missing completed ISO: $STAGED_ISO"
  fi
  verify_pending_iso
fi

printf '[1/7] Preflight\n'
if [[ "$RESUME_AFTER_ISO" -eq 0 ]]; then
  printf '[verify] Checking package archive checksums\n'
  (
    cd "$REPO"
    sha256sum -c SHA256SUMS >"$WORK/repo-check.log"
  )
fi
printf '[verify] Checking startup scripts and running desktop tests\n'
find "$ROOT/scripts" "$ROOT/tests" -type f -name '*.sh' -print0 |
  xargs -0 -n1 bash -n
grep -q 'GENERAL.NM-MANAGED' "$ROOT/packages/ooonana/usr/lib/ooonana/ui/wifi_app.py"
if grep -q 'GENERAL.MANAGED' "$ROOT/packages/ooonana/usr/lib/ooonana/ui/wifi_app.py"; then
  die "Wi-Fi UI uses invalid GENERAL.MANAGED field"
fi
if grep -q '"device", "set", device, "managed"' "$ROOT/packages/ooonana/usr/lib/ooonana/ui/wifi_app.py"; then
  die "Wi-Fi UI changes NetworkManager ownership directly"
fi
grep -q 'wifi.backend=wpa_supplicant' "$ROOT/scripts/build-full-i3-rootfs.sh"
grep -q 'auth-polkit=false' "$ROOT/scripts/build-full-i3-rootfs.sh"
grep -q 'CONFIG_UHID=y' "$ROOT/configs/kernel/ooonana-minimal-x86_64.fragment"
grep -q 'CONFIG_INPUT_UINPUT=y' "$ROOT/configs/kernel/ooonana-minimal-x86_64.fragment"
grep -q 'start_wpa_supplicant' "$ROOT/scripts/build-full-i3-rootfs.sh"
grep -q 'org.freedesktop.DBus.StartServiceByName' "$ROOT/scripts/build-full-i3-rootfs.sh"
if grep -q ' -f /var/log/wpa_supplicant.log' "$ROOT/scripts/build-full-i3-rootfs.sh"; then
  die "supplicant daemon still uses foreground logging option"
fi
if grep -q '"$supplicant" -u' "$ROOT/scripts/build-full-i3-rootfs.sh"; then
  die "supplicant daemon still uses conflicting D-Bus mode"
fi
grep -q 'Do not validate certificate' "$ROOT/packages/ooonana/usr/lib/ooonana/ui/wifi_app.py"
grep -q 'WPA2/WPA3 Enterprise' "$ROOT/packages/ooonana/usr/lib/ooonana/ui/wifi_app.py"
grep -q 'wifi-3d-fusion' "$ROOT/packages/ooonana/usr/lib/ooonana/ui/wifi_app.py"
grep -q '/newroot/mnt/ooonana-live/boot-device' "$ROOT/scripts/build-full-i3-live-initramfs.sh"
grep -q 'parent_disk_name()' "$ROOT/scripts/build-full-i3-live-initramfs.sh"
grep -q 'persistence_mode="usb"' "$ROOT/scripts/build-full-i3-live-initramfs.sh"
grep -q '/persist/overlay/upper' "$ROOT/scripts/build-full-i3-live-initramfs.sh"
if grep -q '/newroot/run/ooonana-live' "$ROOT/scripts/build-full-i3-live-initramfs.sh"; then
  die "live initramfs writes state into ephemeral /run"
fi
grep -q 'class MediaWindow' "$ROOT/packages/ooonana/usr/lib/ooonana/ui/controls_app.py"
grep -q 'exec = ooonana-media-status' "$ROOT/scripts/build-full-i3-rootfs.sh"
bash "$ROOT/tests/test-logo-sync.sh"
PYTHONDONTWRITEBYTECODE=1 bash "$ROOT/tests/test-installer.sh"
bash "$ROOT/tests/test-gui-installer.sh"
bash "$ROOT/tests/test-ooonana-setup.sh"
# Small UI fixtures include bounded fsync tests. Keep them off the release loopback.
native_ui_tmp="${TMPDIR:-/tmp}"
if [[ -n "${OOONANA_STAGE_BACKING_IMAGE:-}" ]]; then
  native_ui_tmp=/tmp
fi
TMPDIR="$native_ui_tmp" PYTHONDONTWRITEBYTECODE=1 bash "$ROOT/tests/test-native-ui.sh"
bash "$ROOT/tests/test-full-i3-live-initramfs.sh"
bash "$ROOT/tests/test-qemu-service-smoke-source.sh"

if [[ "$PREFLIGHT_ONLY" -eq 1 ]]; then
  printf 'OOONANA_RELEASE_PREFLIGHT_OK\n'
  exit 0
fi

if [[ "$RESUME_AFTER_ISO" -eq 0 ]]; then
  rm -f "$NEW_ISO" "$STAGED_ISO"
  input_fingerprint="$(release_input_fingerprint)"

  if [[ "$RESUME_AFTER_ROOTFS" -eq 0 ]]; then
    rm -rf "$STAGE_DIR"
    mkdir -p "$STAGE_DIR/ooonana-kernel" "$STAGE_DIR/firmware-cache"
    install -m 0755 "$KERNEL" "$STAGE_DIR/ooonana-kernel/vmlinuz-ooonana"
    cp -a "$REPO" "$STAGE_DIR/full-i3-repo"
    cp -a "$BUILD_DIR/firmware-cache/." "$STAGE_DIR/firmware-cache/"
    printf '%s\n' "$input_fingerprint" >"$STAGE_DIR/.release-inputs.sha256"
  else
    if [[ ! -f "$STAGE_DIR/.ooonana-rootfs-complete" ]]; then
      [[ -d "$STAGE_DIR/full-i3-rootfs" &&
         -s "$STAGE_DIR/ooonana-scratch-initramfs.cpio.gz" ]] ||
        die "resume stage is incomplete; rerun without --resume-after-rootfs"
      printf '[resume] Recovering completed rootfs after interrupted optional export\n'
    fi
    release_inputs_match "$(cat "$STAGE_DIR/.release-inputs.sha256" 2>/dev/null || true)" ||
      die "resume stage inputs changed; rerun without --resume-after-rootfs"
    [[ -s "$STAGE_DIR/ooonana-kernel/vmlinuz-ooonana" ]] ||
      die "resume stage missing kernel; rerun without --resume-after-rootfs"
    [[ -s "$STAGE_DIR/full-i3-repo/index.tsv" ]] ||
      die "resume stage missing package repo; rerun without --resume-after-rootfs"
    [[ -d "$STAGE_DIR/full-i3-rootfs" ]] ||
      die "resume stage missing full rootfs; rerun without --resume-after-rootfs"
  fi

  printf '[2/7] Scratch rootfs\n'
  check_build_budget || die "Windows backing space changed"
  if [[ "$RESUME_AFTER_ROOTFS" -eq 0 ]]; then
    bash "$ROOT/scripts/build-scratch-rootfs.sh" --work-dir "$STAGE_DIR" --force
    bash "$ROOT/scripts/build-scratch-initramfs.sh" --work-dir "$STAGE_DIR" --force

    printf '[3/7] Full rootfs\n'
    check_build_budget || die "Windows backing space changed"
    # Bash loads the whole sourced script before the long package install.
    bash -c 'source "$0" "$@"' "$ROOT/scripts/build-full-i3-rootfs.sh" \
      --work-dir "$STAGE_DIR" \
      --repo "$STAGE_DIR/full-i3-repo" \
      "${browser_options[@]}" \
      --force </dev/null
  else
    printf 'Reusing completed scratch and full rootfs\n'
    [[ -s "$STAGE_DIR/ooonana-scratch-initramfs.cpio.gz" ]] ||
      die "missing scratch initramfs; rerun without --resume-after-rootfs"
  fi

  ROOTFS="$STAGE_DIR/full-i3-rootfs"
  for command_name in python3 ooonana nmcli bluetoothctl sudo su; do
    if [[ ! -x "$ROOTFS/usr/bin/$command_name" &&
          ! -x "$ROOTFS/bin/$command_name" &&
          ! -x "$ROOTFS/usr/sbin/$command_name" ]]; then
      die "generated rootfs missing: $command_name"
    fi
  done
  [[ -x "$ROOTFS/usr/libexec/dbus-daemon-launch-helper" ]] ||
    die "generated rootfs missing: dbus-daemon-launch-helper"
  [[ "$(stat -c %a "$ROOTFS/usr/libexec/dbus-daemon-launch-helper")" == "4750" ]] ||
    die "dbus-daemon-launch-helper has unsafe mode"
  [[ "$(stat -c %g "$ROOTFS/usr/libexec/dbus-daemon-launch-helper")" == "81" ]] ||
    die "dbus-daemon-launch-helper has wrong group"
  require_rootfs_text() {
    grep -Fq -- "$2" "$ROOTFS/$1" || die "generated rootfs check failed: $1 needs $2"
  }
  require_rootfs_text usr/lib/ooonana/ui/wifi_app.py 'GENERAL.NM-MANAGED'
  if grep -q 'GENERAL.MANAGED' "$ROOTFS/usr/lib/ooonana/ui/wifi_app.py"; then
    die "generated Wi-Fi UI uses invalid GENERAL.MANAGED field"
  fi
  if grep -q '"device", "set", device, "managed"' "$ROOTFS/usr/lib/ooonana/ui/wifi_app.py"; then
    die "generated Wi-Fi UI changes NetworkManager ownership directly"
  fi
  require_rootfs_text usr/lib/ooonana/ui/wifi_app.py 'WPA2/WPA3 Enterprise'
  cmp -s "$ROOT/packages/ooonana/usr/lib/ooonana/ui/signal_map.py" "$ROOTFS/usr/lib/ooonana/ui/signal_map.py" ||
    die "generated rootfs signal map differs from current source"
  require_rootfs_text etc/NetworkManager/NetworkManager.conf 'wifi.backend=wpa_supplicant'
  require_rootfs_text etc/NetworkManager/NetworkManager.conf 'auth-polkit=false'
  require_rootfs_text etc/NetworkManager/NetworkManager.conf 'managed=1'
  require_rootfs_text usr/bin/ooonana-service-repair 'start_wpa_supplicant'
  require_rootfs_text usr/bin/ooonana-service-repair 'org.freedesktop.DBus.StartServiceByName'
  [[ -x "$ROOTFS/usr/bin/ooonana-service-watchdog" ]] ||
    die "generated rootfs missing: ooonana-service-watchdog"
  [[ -x "$ROOTFS/usr/bin/ooonana-media-control" ]] ||
    die "generated rootfs missing: ooonana-media-control"
  [[ -x "$ROOTFS/usr/bin/ooonana-media-status" ]] ||
    die "generated rootfs missing: ooonana-media-status"
  require_rootfs_text usr/bin/ooonana-service-watchdog 'ooonana-service-repair force-wifi'
  require_rootfs_text usr/bin/ooonana-service-watchdog 'ooonana-service-repair force-bluetooth'
  if grep -q ' -f /var/log/wpa_supplicant.log' "$ROOTFS/usr/bin/ooonana-service-repair"; then
    die "generated supplicant daemon uses foreground logging option"
  fi
  if grep -q '"$supplicant" -u' "$ROOTFS/usr/bin/ooonana-service-repair"; then
    die "generated supplicant daemon uses conflicting D-Bus mode"
  fi
  cmp -s "$ROOTFS/usr/share/ooonana/logo.txt" "$ROOTFS/usr/share/ooonana/boot-logo.txt" ||
    die "generated rootfs boot logo differs from canonical logo"
  require_rootfs_text etc/ooonana/picom.conf 'shadow = false'
  require_rootfs_text etc/init.d/rcS 'governor="schedutil"'
  require_rootfs_text etc/init.d/rcS '/mnt/ooonana-live/persistence-mode'
  require_rootfs_text etc/init.d/rcS 'mount -t tmpfs -o mode=1777,nosuid,nodev tmpfs /tmp'
  python3 "$ROOT/tests/audit-full-i3-runtime.py" "$ROOTFS" --kernel-config "$KERNEL_CONFIG" "${browser_options[@]}"
  : >"$STAGE_DIR/.ooonana-rootfs-complete"
  if [[ -s "$STAGE_DIR/ooonana-full-i3-rootfs.tar.gz" ]]; then
    rootfs_tar="$STAGE_DIR/ooonana-full-i3-rootfs.tar.gz"
    rootfs_cache="$BUILD_DIR/${ISO_NAME%.iso}-rootfs.tar.gz"
    rootfs_cache_part="$rootfs_cache.part"
    export_rootfs_tarball="${OOONANA_EXPORT_ROOTFS_TARBALL:-auto}"
    build_fstype="$(findmnt -n -o FSTYPE --target "$BUILD_DIR" 2>/dev/null || true)"

    if [[ "$export_rootfs_tarball" == 0 ||
          ( "$export_rootfs_tarball" == auto && "$build_fstype" == 9p ) ]]; then
      printf '[cache] Skipping optional rootfs tarball export on %s storage\n' \
        "${build_fstype:-unknown}"
    else
      rm -f "$rootfs_cache_part"
      if dd if="$rootfs_tar" of="$rootfs_cache_part" bs=8M conv=fsync status=none &&
         [[ "$(stat -c %s "$rootfs_cache_part")" == "$(stat -c %s "$rootfs_tar")" ]]; then
        mv -f "$rootfs_cache_part" "$rootfs_cache"
        printf '[cache] Rootfs tarball exported: %s\n' "$rootfs_cache"
      else
        printf '[cache] WARNING: optional rootfs tarball export failed; continuing ISO build\n' >&2
        rm -f "$rootfs_cache_part"
      fi
    fi
    rm -f "$rootfs_tar"
  fi

  printf '[4/7] Live and installer images\n'
  check_build_budget || die "Windows backing space changed"
  bash "$ROOT/scripts/build-full-i3-live-initramfs.sh" --work-dir "$STAGE_DIR" --force
  bash "$ROOT/scripts/build-full-i3-disk.sh" --work-dir "$STAGE_DIR" --force

  printf '[5/7] ISO\n'
  check_build_budget || die "Windows backing space changed"
  printf '[iso] Building in WSL-native storage: %s\n' "$STAGED_ISO"
  bash "$ROOT/scripts/build-full-i3-iso.sh" \
    --work-dir "$STAGE_DIR" \
    --iso "$STAGED_ISO" \
    --force
  sha256sum "$STAGED_ISO" | awk '{print $1}' >"$STAGE_DIR/.release-iso.sha256"
  sync -f "$STAGE_DIR"
  VERIFY_ISO="$STAGED_ISO"
else
  printf '[2-5/7] Reusing completed ISO: %s\n' "$VERIFY_ISO"
fi

printf '[6/7] Verification\n'
check_build_budget || die "Windows backing space changed"
if [[ "$VERIFY_IN_RAM" -eq 1 ]]; then
  verification_guest_mib="${OOONANA_QEMU_MEMORY:-1536}"
  [[ "$verification_guest_mib" =~ ^[1-9][0-9]*$ ]] &&
    (( verification_guest_mib >= 1024 )) || die "invalid QEMU service RAM budget"
  (( verification_guest_mib >= 2048 )) || verification_guest_mib=2048
  prepare_ram_media "$VERIFY_ISO" "$verification_guest_mib" || die "RAM media preparation failed"
  VERIFY_ISO="$RAM_MEDIA_ISO"
elif [[ -n "$VERIFY_DISK_DIR" ]]; then
  # Service smoke already runs at 1536 MiB. Use that same proven VM size for
  # simple BIOS/UEFI startup probes too; physical/live-system RAM is unchanged.
  BOOT_MEMORY="${OOONANA_QEMU_MEMORY:-1536}"
  prepare_disk_media "$VERIFY_ISO" "$BOOT_MEMORY" "$VERIFY_DISK_DIR" || die "disk media preparation failed"
  VERIFY_ISO="$DISK_MEDIA_ISO"
fi
if [[ "$VERIFY_ISO" != "$DISK_MEDIA_ISO" &&
      "$(findmnt -n -o FSTYPE --target "$VERIFY_ISO" 2>/dev/null || true)" == "9p" ]]; then
  SOURCE_ISO="$VERIFY_ISO"
  VERIFY_ISO="$WORK/ooonana-full-i3.iso"
  printf '[verify] Copying ISO to WSL-native storage for QEMU\n'
  cp "$SOURCE_ISO" "$VERIFY_ISO"
  [[ "$(stat -c %s "$VERIFY_ISO")" == "$(stat -c %s "$SOURCE_ISO")" ]] ||
    die "verification ISO copy is incomplete"
  sync "$VERIFY_ISO"
fi
printf '[verify] Checking USB layout and boot files\n'
bash "$ROOT/scripts/verify-rufus-iso.sh" --iso "$VERIFY_ISO" --edition full-i3
bash "$ROOT/tests/qemu-service-smoke.sh" --iso-runtime "${browser_options[@]}" "$VERIFY_ISO"

boot_check() {
  local name="$1"
  shift
  local log="$WORK/$name.log"
  local status=0 serial_fd phase=menu timed_out=0
  local deadline=$((SECONDS + 300))

  printf '[verify] Testing %s startup in QEMU\n' "${name^^}"
  : >"$log"
  mkfifo "$WORK/$name.in"
  exec {serial_fd}<>"$WORK/$name.in"
  qemu-system-x86_64 \
    -accel "$QEMU_ACCEL" -machine q35 -m "$BOOT_MEMORY" -smp 2 \
    "$@" \
    -cdrom "$VERIFY_ISO" -boot d \
    -display none -serial stdio -monitor none -no-reboot \
    <&"$serial_fd" >"$log" 2>&1 &
  QEMU_PID=$!

  while kill -0 "$QEMU_PID" 2>/dev/null; do
    if ! verification_guest_log_ok "$log"; then
      tail -200 "$log" >&2
      die "$name guest storage/memory/kernel failure"
    fi
    firmware_probe_step "$log" "$serial_fd" || die "$name boot missed $(firmware_probe_target "$phase")"
    if [[ "$phase" == ready ]]; then break; fi
    if (( SECONDS >= deadline )); then
      timed_out=1
      break
    fi
    case "$phase" in menu|prompt) sleep 0.1 ;; *) sleep 1 ;; esac
  done

  exec {serial_fd}>&-
  if [[ "$phase" == ready || "$timed_out" == 1 ]]; then
    kill "$QEMU_PID" 2>/dev/null || true
  fi
  wait "$QEMU_PID" 2>/dev/null || status=$?
  QEMU_PID=""
  if ! verification_guest_log_ok "$log"; then
    tail -200 "$log" >&2
    die "$name guest storage/memory/kernel failure"
  fi
  if ! firmware_probe_ready "$log"; then
    tail -200 "$log" >&2
    if (( timed_out )); then
      die "$name boot timed out after 300s waiting for $(firmware_probe_target "$phase")"
    fi
    die "$name QEMU exited (status $status) before $(firmware_probe_target "$phase")"
  fi
  printf 'PASS: %s boot\n' "$name"
}

if [[ "$RUN_BOOT_MATRIX" -eq 1 ]]; then
  xorriso -osirrox on -indev "$VERIFY_ISO" -extract /boot/grub/grub.cfg "$WORK/probe.cfg" \
    >/dev/null 2>&1 || die "cannot read ISO boot menu for firmware checks"
  probe_commands="$(firmware_probe_commands "$WORK/probe.cfg")" ||
    die "unrecognized Try Ooonana boot entry; refusing to substitute boot commands"
  boot_check bios

  uefi_args=()
  if [[ -f /usr/share/ovmf/OVMF.fd ]]; then
    uefi_args=(-bios /usr/share/ovmf/OVMF.fd)
  elif [[ -f /usr/share/OVMF/OVMF.fd ]]; then
    uefi_args=(-bios /usr/share/OVMF/OVMF.fd)
  elif [[ -f /usr/share/OVMF/OVMF_CODE_4M.fd && -f /usr/share/OVMF/OVMF_VARS_4M.fd ]]; then
    OVMF_VARS="$WORK/OVMF_VARS.fd"
    cp /usr/share/OVMF/OVMF_VARS_4M.fd "$OVMF_VARS"
    uefi_args=(
      -drive "if=pflash,format=raw,unit=0,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd"
      -drive "if=pflash,format=raw,unit=1,file=$OVMF_VARS"
    )
  elif [[ -f /usr/share/OVMF/OVMF_CODE.fd ]]; then
    uefi_args=(-bios /usr/share/OVMF/OVMF_CODE.fd)
  else
    die "OVMF firmware missing; cannot verify UEFI boot"
  fi
  boot_check uefi "${uefi_args[@]}"
fi

printf '[7/7] Promote\n'
check_build_budget || die "Windows backing space changed"
iso_sha256="$(sha256sum "$VERIFY_ISO" | awk '{ print $1 }')"
iso_size="$(stat -c %s "$VERIFY_ISO")"
if [[ "$VERIFY_ISO" != "$NEW_ISO" ]]; then
  printf '[promote] Copying verified ISO to release storage\n'
  cp -f "$VERIFY_ISO" "$NEW_ISO"
  [[ "$(stat -c %s "$NEW_ISO")" == "$iso_size" ]] ||
    die "release ISO copy is incomplete"
  sync "$NEW_ISO"
  printf '%s  %s\n' "$iso_sha256" "$NEW_ISO" | sha256sum -c - >/dev/null ||
    die "release ISO copy hash mismatch; refusing promotion"
fi
cleanup_ram_media || die "verification media still busy; refusing promotion"
cleanup_disk_media || die "disk verification media cleanup failed; refusing promotion"
check_stage_space
mv -f "$NEW_ISO" "$ISO"
printf '%s  %s\n' "$iso_sha256" "$ISO_NAME" >"$ISO.sha256"
sync
rm -rf "$STAGE_DIR"
printf 'ISO: %s (%s bytes)\n' "$ISO" "$iso_size"
cat "$ISO.sha256"
printf 'OOONANA_REBUILD_COMPLETE\n'
