#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=lib/common.sh
source "$ROOT/scripts/lib/common.sh"

WORK_DIR="$(ooonana_default_build_dir)"
KERNEL_SOURCE="$WORK_DIR/linux"
KERNEL_BUILD="$WORK_DIR/kernel-build"
KERNEL_OUT="$WORK_DIR/ooonana-kernel"
KERNEL="$KERNEL_OUT/vmlinuz-ooonana"
DEFCONFIG="x86_64_defconfig"
CONFIG=""
CONFIG_FRAGMENTS=()
JOBS="${OOONANA_KERNEL_JOBS:-$(command -v nproc >/dev/null 2>&1 && nproc || printf '2')}"
DRY_RUN=0
FORCE=0
RESUME=0
FRAGMENT_STAGE=""

cleanup() {
  if [[ "$DRY_RUN" -eq 0 && -n "$FRAGMENT_STAGE" && -d "$FRAGMENT_STAGE" ]]; then
    rm -rf "$FRAGMENT_STAGE"
  fi
}
trap cleanup EXIT

usage() {
  cat <<'USAGE'
Build Ooonana Linux kernel.

Usage:
  scripts/build-kernel.sh [options]

Options:
  --work-dir PATH   Build directory (default: /var/tmp/ooonana-os/build)
  --source PATH     Linux source tree (default: WORK_DIR/linux)
  --build-dir PATH  Kernel object directory (default: WORK_DIR/kernel-build)
  --out-dir PATH    Kernel output directory (default: WORK_DIR/ooonana-kernel)
  --kernel PATH     Kernel output path (default: OUT_DIR/vmlinuz-ooonana)
  --defconfig NAME  Kernel defconfig target (default: x86_64_defconfig)
  --config PATH     Existing .config to copy before olddefconfig
  --config-fragment PATH  Merge or append kernel config fragment
  --jobs N          Parallel make jobs (default: nproc)
  --dry-run         Print build commands only
  --resume          Continue an interrupted build with existing .config
  --force           Delete kernel build/output before building
  -h, --help        Show help
USAGE
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --work-dir) WORK_DIR="$2"; KERNEL_SOURCE="$2/linux"; KERNEL_BUILD="$2/kernel-build"; KERNEL_OUT="$2/ooonana-kernel"; KERNEL="$2/ooonana-kernel/vmlinuz-ooonana"; shift 2 ;;
    --source) KERNEL_SOURCE="$2"; shift 2 ;;
    --build-dir) KERNEL_BUILD="$2"; shift 2 ;;
    --out-dir) KERNEL_OUT="$2"; KERNEL="$2/vmlinuz-ooonana"; shift 2 ;;
    --kernel) KERNEL="$2"; shift 2 ;;
    --defconfig) DEFCONFIG="$2"; shift 2 ;;
    --config) CONFIG="$2"; shift 2 ;;
    --config-fragment) CONFIG_FRAGMENTS+=("$2"); shift 2 ;;
    --jobs) JOBS="$2"; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    --resume) RESUME=1; shift ;;
    --force) FORCE=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) ooonana_die "unknown option: $1" ;;
  esac
done

if [[ "${#CONFIG_FRAGMENTS[@]}" -eq 0 && -f "$ROOT/configs/kernel/ooonana-minimal-x86_64.fragment" ]]; then
  CONFIG_FRAGMENTS+=("$ROOT/configs/kernel/ooonana-minimal-x86_64.fragment")
fi

run_cmd() {
  if [[ "$DRY_RUN" -eq 1 ]]; then
    ooonana_print_command "$@"
  else
    "$@"
  fi
}

absolute_path() {
  local path="$1"
  local dir base
  if [[ "$path" == /* ]]; then
    printf '%s\n' "$path"
    return 0
  fi

  dir="$(dirname "$path")"
  base="$(basename "$path")"
  printf '%s/%s\n' "$(cd "$dir" && pwd)" "$base"
}

validate_source() {
  [[ -f "$KERNEL_SOURCE/Makefile" ]] || ooonana_die "missing Linux Makefile: $KERNEL_SOURCE"
  [[ -d "$KERNEL_SOURCE/arch/x86" ]] || ooonana_die "missing x86 kernel arch tree: $KERNEL_SOURCE/arch/x86"
  if [[ -n "$CONFIG" ]]; then
    [[ -f "$CONFIG" ]] || ooonana_die "missing kernel config: $CONFIG"
  fi
  local fragment
  for fragment in "${CONFIG_FRAGMENTS[@]}"; do
    [[ -f "$fragment" ]] || ooonana_die "missing kernel config fragment: $fragment"
  done
}

append_config_fragment() {
  local fragment="$1"
  if [[ "$DRY_RUN" -eq 1 ]]; then
    ooonana_print_command sh -c "cat '$fragment' >> '$KERNEL_BUILD/.config'"
  else
    cat "$fragment" >> "$KERNEL_BUILD/.config"
  fi
}

apply_config_fragments() {
  local merge_script="$KERNEL_SOURCE/scripts/kconfig/merge_config.sh"
  local fragment
  local absolute_fragments=()
  local merge_fragments=()
  local index=0

  [[ "${#CONFIG_FRAGMENTS[@]}" -gt 0 ]] || return 0

  for fragment in "${CONFIG_FRAGMENTS[@]}"; do
    absolute_fragments+=("$(absolute_path "$fragment")")
  done

  if [[ -f "$merge_script" ]]; then
    if [[ "$DRY_RUN" -eq 1 ]]; then
      FRAGMENT_STAGE="${TMPDIR:-/tmp}/ooonana-kernel-fragments"
      ooonana_print_command mkdir -p "$FRAGMENT_STAGE"
    else
      FRAGMENT_STAGE="$(mktemp -d "${TMPDIR:-/tmp}/ooonana-kernel-fragments.XXXXXXXXXX")"
    fi

    for fragment in "${absolute_fragments[@]}"; do
      index=$((index + 1))
      merge_fragments+=("$FRAGMENT_STAGE/fragment-$index.config")
      run_cmd cp "$fragment" "$FRAGMENT_STAGE/fragment-$index.config"
    done

    (cd "$KERNEL_SOURCE" && run_cmd bash scripts/kconfig/merge_config.sh -O "$KERNEL_BUILD" "$KERNEL_BUILD/.config" "${merge_fragments[@]}")
    return 0
  fi

  for fragment in "${absolute_fragments[@]}"; do
    append_config_fragment "$fragment"
  done
}

write_kernel_env() {
  local resolved_config="$KERNEL_OUT/config-ooonana"
  local config_sha kernel_sha kernel_version
  kernel_version="$(make -s -C "$KERNEL_SOURCE" O="$KERNEL_BUILD" kernelversion)"
  [[ "$kernel_version" =~ ^[0-9]+\.[0-9]+\.[0-9]+[-._+a-zA-Z0-9]*$ ]] ||
    ooonana_die "invalid kernel version: $kernel_version"
  config_sha="$(sha256sum "$resolved_config" | awk '{ print $1 }')"
  kernel_sha="$(sha256sum "$KERNEL" | awk '{ print $1 }')"
  cat > "$KERNEL_OUT/kernel.env" <<EOF
OOONANA_KERNEL=$KERNEL
OOONANA_KERNEL_SHA256=$kernel_sha
OOONANA_KERNEL_VERSION=$kernel_version
OOONANA_KERNEL_SOURCE=$KERNEL_SOURCE
OOONANA_KERNEL_BUILD=$KERNEL_BUILD
OOONANA_KERNEL_DEFCONFIG=$DEFCONFIG
OOONANA_KERNEL_CONFIG=$resolved_config
OOONANA_KERNEL_CONFIG_SHA256=$config_sha
EOF
}

verify_required_config() {
  local symbol
  local required=(
    BLK_DEV_INITRD DEVTMPFS EXT4_FS ISO9660_FS OVERLAY_FS FUSE_FS CUSE
    SWAP ZRAM ZRAM_BACKEND_LZ4 ZRAM_DEF_COMP_LZ4
    HWMON SENSORS_CORETEMP SENSORS_K10TEMP SENSORS_DRIVETEMP NVME_HWMON
    IKCONFIG IKCONFIG_PROC
    EFI EFI_STUB EFIVAR_FS
    USER_NS SECCOMP_FILTER
    HID_MULTITOUCH I2C_HID_ACPI SAMSUNG_GALAXYBOOK
    CFG80211 MAC80211 IWLWIFI IWLMVM FW_LOADER_COMPRESS_ZSTD
    BT BT_HCIBTUSB UHID INPUT_UINPUT
    SND_HDA_INTEL SND_SOC_SOF_HDA_LINK SND_SOC_SOF_HDA_GENERIC
    SND_SOC_SOF_HDA_AUDIO_CODEC SND_SOC_HDAC_HDA
    SND_SOC_INTEL_SKL_HDA_DSP_GENERIC_MACH
    SND_SOC_SOF_METEORLAKE SND_SOC_SOF_INTEL_MTL
    SND_SOC_SOF_INTEL_SOUNDWIRE_LINK_BASELINE SND_SOC_SOF_IPC4
    SND_SOC_INTEL_SOUNDWIRE_SOF_MACH SND_SOC_MAX98390
    DRM_I915 DRM_AMDGPU DRM_NOUVEAU USB_XHCI_HCD USB_ROLE_SWITCH
    TYPEC TYPEC_UCSI UCSI_ACPI BLK_DEV_NVME MMC_SDHCI_ACPI R8169
    IPV6 VLAN_8021Q TUN
    VFAT_FS EXFAT_FS SND_USB_AUDIO USB_VIDEO_CLASS USB_RTL8152
  )

  [[ "$DRY_RUN" -eq 0 ]] || return 0
  [[ "${OOONANA_VERIFY_HARDWARE_CONFIG:-1}" = "1" ]] || return 0
  for symbol in "${required[@]}"; do
    grep -qx "CONFIG_${symbol}=y" "$KERNEL_BUILD/.config" ||
      ooonana_die "required kernel option did not resolve: CONFIG_${symbol}=y"
  done
}

verify_config_fragments() {
  local fragment option requested
  declare -A expected=()

  [[ "$DRY_RUN" -eq 0 ]] || return 0
  for fragment in "${CONFIG_FRAGMENTS[@]}"; do
    while IFS= read -r requested; do
      [[ -n "$requested" ]] || continue
      if [[ "$requested" == \#* ]]; then
        option="${requested#\# }"
        option="${option%% *}"
      else
        option="${requested%%=*}"
      fi
      expected["$option"]="$requested"
    done < <(grep -E '^(CONFIG_[A-Z0-9_]+=.*|# CONFIG_[A-Z0-9_]+ is not set)$' "$fragment")
  done
  for option in "${!expected[@]}"; do
    requested="${expected[$option]}"
    grep -Fqx -- "$requested" "$KERNEL_BUILD/.config" ||
      ooonana_die "kernel option did not resolve: $requested"
  done
}

main() {
  ooonana_require_linux
  ooonana_require_commands awk make install cp mkdir dirname chmod mktemp grep rm sha256sum
  validate_source
  [[ "$RESUME" -eq 0 || "$FORCE" -eq 0 ]] ||
    ooonana_die "--resume and --force cannot be combined"

  if [[ "$FORCE" -eq 1 ]]; then
    run_cmd rm -rf "$KERNEL_BUILD"
    run_cmd rm -f "$KERNEL" "$KERNEL_OUT/kernel.env" "$KERNEL_OUT/config-ooonana"
  fi

  run_cmd mkdir -p "$KERNEL_BUILD" "$KERNEL_OUT" "$(dirname "$KERNEL")"

  if [[ "$RESUME" -eq 1 ]]; then
    [[ -s "$KERNEL_BUILD/.config" ]] ||
      ooonana_die "cannot resume: missing $KERNEL_BUILD/.config"
  elif [[ -n "$CONFIG" ]]; then
    run_cmd cp "$CONFIG" "$KERNEL_BUILD/.config"
  else
    run_cmd make -C "$KERNEL_SOURCE" O="$KERNEL_BUILD" "$DEFCONFIG"
  fi

  if [[ "$RESUME" -eq 0 ]]; then
    apply_config_fragments
    run_cmd make -C "$KERNEL_SOURCE" O="$KERNEL_BUILD" olddefconfig
  fi
  verify_config_fragments
  verify_required_config
  run_cmd make -C "$KERNEL_SOURCE" O="$KERNEL_BUILD" -j "$JOBS" bzImage

  if [[ "$DRY_RUN" -eq 1 ]]; then
    ooonana_print_command install -m 0644 "$KERNEL_BUILD/arch/x86/boot/bzImage" "$KERNEL"
    printf 'OOONANA_KERNEL=%s\n' "$KERNEL"
    exit 0
  fi

  [[ -f "$KERNEL_BUILD/arch/x86/boot/bzImage" ]] || ooonana_die "kernel build did not produce bzImage"
  install -m 0644 "$KERNEL_BUILD/arch/x86/boot/bzImage" "$KERNEL"
  install -m 0644 "$KERNEL_BUILD/.config" "$KERNEL_OUT/config-ooonana"
  write_kernel_env
  chmod a+r "$KERNEL" "$KERNEL_OUT/config-ooonana" "$KERNEL_OUT/kernel.env"

  ooonana_log "kernel ready: $KERNEL"
}

main "$@"
