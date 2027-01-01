#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORKFLOW="$ROOT/.github/workflows/build-ooonana-packages.yml"
GITLAB_CI="$ROOT/.gitlab-ci.yml"
IMPORTER="$ROOT/scripts/import-apk-package.sh"
BUILDER="$ROOT/scripts/build-package-repo.sh"
KERNEL_PACKAGER="$ROOT/scripts/build-kernel-package.sh"
CORE_PACKAGER="$ROOT/scripts/build-ooonana-core-package.sh"
OPENVINO_PACKAGER="$ROOT/scripts/build-openvino-chat-package.sh"
DEVICECHAT_PACKAGER="$ROOT/scripts/build-devicechat-package.sh"
BUNANACHAT_PACKAGER="$ROOT/scripts/build-bunanachat-linux-package.sh"
WINE_PACKAGER="$ROOT/scripts/build-wine-compat-package.sh"
WINDOWS_CHAT_PACKAGER="$ROOT/scripts/build-ooonana-chat-windows-package.sh"
R2_PUBLISHER="$ROOT/scripts/publish-r2-repo.sh"
README="$ROOT/README.md"
DEFAULT_PROFILE="$ROOT/configs/packages/ooonana-repo.list"
CLOUD_PROFILE="$ROOT/configs/packages/ooonana-cloud.list"
FULL_I3_PROFILE="$ROOT/configs/packages/full-i3.list"
BOTH_PROFILE="$ROOT/configs/packages/both.list"

fail() {
  printf 'FAIL: %s\n' "$*" >&2
  exit 1
}

assert_contains() {
  local haystack="$1"
  local needle="$2"
  [[ "$haystack" == *"$needle"* ]] || fail "missing: $needle"
}

[[ -x "$IMPORTER" ]] || fail "missing executable importer"
[[ -x "$BUILDER" ]] || fail "missing executable package repo builder"
[[ -x "$KERNEL_PACKAGER" ]] || fail "missing executable kernel package builder"
[[ -x "$CORE_PACKAGER" ]] || fail "missing executable core package builder"
[[ -x "$OPENVINO_PACKAGER" ]] || fail "missing executable OpenVINO package builder"
[[ -x "$DEVICECHAT_PACKAGER" ]] || fail "missing executable DeviceChat package builder"
[[ -x "$BUNANACHAT_PACKAGER" ]] || fail "missing executable BunanaChat package builder"
[[ -x "$WINE_PACKAGER" ]] || fail "missing executable Wine package builder"
[[ -x "$WINDOWS_CHAT_PACKAGER" ]] || fail "missing executable Windows chat package builder"
[[ -x "$R2_PUBLISHER" ]] || fail "missing executable R2 publisher"
[[ -f "$WORKFLOW" ]] || fail "missing package workflow"
[[ -f "$GITLAB_CI" ]] || fail "missing GitLab CI"
[[ -f "$DEFAULT_PROFILE" ]] || fail "missing default package profile"
[[ -f "$CLOUD_PROFILE" ]] || fail "missing cloud package profile"
[[ -f "$FULL_I3_PROFILE" ]] || fail "missing full-i3 package profile"
[[ -f "$BOTH_PROFILE" ]] || fail "missing both package profile"

default_profile="$(<"$DEFAULT_PROFILE")"
cloud_profile="$(<"$CLOUD_PROFILE")"
full_i3_profile="$(<"$FULL_I3_PROFILE")"
both_profile="$(<"$BOTH_PROFILE")"
assert_contains "$default_profile" "nano"
assert_contains "$cloud_profile" "nano"
assert_contains "$cloud_profile" "ca-certificates"
assert_contains "$cloud_profile" "python3"
assert_contains "$cloud_profile" "bubblewrap"
assert_contains "$cloud_profile" "xz"
assert_contains "$cloud_profile" "nodejs"
assert_contains "$cloud_profile" "flatpak"
assert_contains "$default_profile" "curl"
assert_contains "$default_profile" "python3"
assert_contains "$both_profile" "nano"
assert_contains "$both_profile" "bash"
assert_contains "$both_profile" "perl"
assert_contains "$both_profile" "curl"
assert_contains "$both_profile" "ca-certificates"
assert_contains "$both_profile" "bubblewrap"
assert_contains "$both_profile" "xz"
for profile in "$BOTH_PROFILE" "$FULL_I3_PROFILE"; do
  if grep -Exq 'vim|nodejs' "$profile"; then fail "Optional developer tools in desktop bundle: $profile"; fi
  grep -Fxq chromium "$profile" || fail "Missing preinstalled browser in $profile"
done
assert_contains "$both_profile" "flatpak"
for package in xdg-desktop-portal xdg-desktop-portal-gtk xdg-document-portal; do
  grep -Fxq "$package" "$FULL_I3_PROFILE" || fail "desktop profile missing $package"
  grep -Fxq "$package" "$BOTH_PROFILE" || fail "combined profile missing $package"
done
assert_contains "$both_profile" "i3wm"
assert_contains "$both_profile" "xorg-server-xephyr"
assert_contains "$both_profile" "chromium"
assert_contains "$both_profile" "nemo"
grep -qx "linux-firmware" "$BOTH_PROFILE" &&
  fail "combined profile includes broad linux-firmware metapackage"
assert_contains "$both_profile" "networkmanager"
assert_contains "$both_profile" "font-awesome-free"
assert_contains "$both_profile" "font-awesome-brands"
assert_contains "$both_profile" "font-misc-misc"
assert_contains "$full_i3_profile" "i3wm"
assert_contains "$full_i3_profile" "xorg-server"
assert_contains "$full_i3_profile" "xorg-server-xephyr"
assert_contains "$full_i3_profile" "libxcb"
assert_contains "$full_i3_profile" "libxau"
assert_contains "$full_i3_profile" "libxdmcp"
assert_contains "$full_i3_profile" "xf86-video-vesa"
assert_contains "$full_i3_profile" "xf86-video-fbdev"
assert_contains "$full_i3_profile" "xf86-input-libinput"
assert_contains "$full_i3_profile" "xf86-input-evdev"
assert_contains "$full_i3_profile" "eudev"
assert_contains "$full_i3_profile" "bash"
assert_contains "$full_i3_profile" "perl"
assert_contains "$full_i3_profile" "i3lock"
assert_contains "$full_i3_profile" "xset"
assert_contains "$full_i3_profile" "grub-efi"
assert_contains "$full_i3_profile" "xsetroot"
assert_contains "$full_i3_profile" "xinput"
assert_contains "$full_i3_profile" "python3"
assert_contains "$full_i3_profile" "polybar"
assert_contains "$full_i3_profile" "rofi"
assert_contains "$full_i3_profile" "yad"
assert_contains "$full_i3_profile" "picom"
assert_contains "$full_i3_profile" "font-awesome-free"
assert_contains "$full_i3_profile" "font-awesome-brands"
assert_contains "$full_i3_profile" "font-misc-misc"
assert_contains "$full_i3_profile" "adwaita-icon-theme"
assert_contains "$full_i3_profile" "dunst"
assert_contains "$full_i3_profile" "chromium"
assert_contains "$full_i3_profile" "nemo"
assert_contains "$full_i3_profile" "geany"
assert_contains "$full_i3_profile" "networkmanager"
assert_contains "$full_i3_profile" "networkmanager-cli"
assert_contains "$full_i3_profile" "py3-cairo"
assert_contains "$full_i3_profile" "networkmanager-tui"
assert_contains "$full_i3_profile" "network-manager-applet"
assert_contains "$full_i3_profile" "blueman"
assert_contains "$full_i3_profile" "bluez"
assert_contains "$full_i3_profile" "iproute2"
assert_contains "$full_i3_profile" "util-linux-misc"
assert_contains "$full_i3_profile" "pulseaudio-utils"
assert_contains "$full_i3_profile" "pipewire-alsa"
assert_contains "$full_i3_profile" "pipewire-spa-bluez"
assert_contains "$full_i3_profile" "wireplumber"
assert_contains "$full_i3_profile" "font-noto-cjk"
assert_contains "$full_i3_profile" "musl-locales"
assert_contains "$full_i3_profile" "iw"
assert_contains "$full_i3_profile" "wireless-tools"
assert_contains "$full_i3_profile" "wpa_supplicant"
assert_contains "$full_i3_profile" "wireless-regdb"
grep -qx "linux-firmware" "$FULL_I3_PROFILE" &&
  fail "full profile includes broad linux-firmware metapackage"
assert_contains "$full_i3_profile" "linux-firmware-i915"
assert_contains "$full_i3_profile" "linux-firmware-intel"
assert_contains "$full_i3_profile" "linux-firmware-amdgpu"
assert_contains "$full_i3_profile" "linux-firmware-brcm"
assert_contains "$full_i3_profile" "linux-firmware-qca"
assert_contains "$full_i3_profile" "linux-firmware-rtl_nic"
assert_contains "$full_i3_profile" "linux-firmware-rtlwifi"
assert_contains "$full_i3_profile" "linux-firmware-rtw88"
assert_contains "$full_i3_profile" "linux-firmware-rtw89"
assert_contains "$full_i3_profile" "sof-firmware"
assert_contains "$full_i3_profile" "mesa-dri-gallium"
assert_contains "$full_i3_profile" "mesa-va-gallium"
assert_contains "$full_i3_profile" "mesa-vulkan-intel"
assert_contains "$full_i3_profile" "alsa-utils"
assert_contains "$full_i3_profile" "arandr"
assert_contains "$full_i3_profile" "pavucontrol"
assert_contains "$full_i3_profile" "maim"
assert_contains "$full_i3_profile" "mpd"
assert_contains "$full_i3_profile" "mpc"
assert_contains "$full_i3_profile" "ncmpcpp"
assert_contains "$full_i3_profile" "ranger"
assert_contains "$full_i3_profile" "htop"
grep -Fxq vim "$ROOT/configs/packages/common-tools.list" || fail "Missing optional Vim package"
assert_contains "$full_i3_profile" "brightnessctl"
assert_contains "$full_i3_profile" "xrandr"
assert_contains "$full_i3_profile" "dosfstools"

workflow="$(<"$WORKFLOW")"
assert_contains "$workflow" "workflow_dispatch:"
assert_contains "$workflow" "packages:"
assert_contains "$workflow" "package_profile:"
assert_contains "$workflow" "alpine_repo:"
assert_contains "$workflow" "kernel_version:"
assert_contains "$workflow" "kernel_url:"
assert_contains "$workflow" "full_i3_profile:"
assert_contains "$workflow" "publish_pages:"
assert_contains "$workflow" "publish_r2:"
assert_contains "$workflow" "r2_bucket:"
assert_contains "$workflow" "r2_prefix:"
assert_contains "$workflow" "r2_public_url:"
assert_contains "$workflow" "scripts/build-package-repo.sh"
assert_contains "$workflow" "scripts/publish-r2-repo.sh"
assert_contains "$workflow" "actions/upload-artifact"
assert_contains "$workflow" "actions/upload-pages-artifact"
assert_contains "$workflow" "actions/deploy-pages"
assert_contains "$workflow" "gh release upload"
assert_contains "$workflow" "awscli"
assert_contains "$workflow" "CLOUDFLARE_ACCOUNT_ID"
assert_contains "$workflow" "R2_ACCESS_KEY_ID"
assert_contains "$workflow" "R2_SECRET_ACCESS_KEY"
assert_contains "$workflow" "OOONANA_REPO_SIGN_KEY_B64"
assert_contains "$workflow" "OOONANA_REPO_PUBLIC_KEY_B64"
assert_contains "$workflow" "--sign-key"
assert_contains "$workflow" "--public-key"
assert_contains "$workflow" "--kernel-url"
assert_contains "$workflow" "--kernel-version"
assert_contains "$workflow" "--kernel-sha256"
assert_contains "$workflow" 'pages_url="https://${OWNER}.github.io/${REPO_NAME}"'
assert_contains "$workflow" 'release_url="https://github.com/${OWNER}/${REPO_NAME}/releases/download/${RELEASE_TAG}/ooonana-package-repo.tar.gz"'
assert_contains "$workflow" 'cloud_url="$release_url"'
[[ "$workflow" != *'default: "nano"'* ]] || fail "workflow default must not be nano-only"
assert_contains "$workflow" "configs/packages/ooonana-cloud.list"
assert_contains "$workflow" "configs/packages/full-i3.list"
assert_contains "$workflow" "configs/packages/both.list"
assert_contains "$workflow" "default: \"configs/packages/both.list\""
assert_contains "$workflow" "default: true"
assert_contains "$workflow" 'default: "6.18.37-3"'
assert_contains "$workflow" 'vmlinuz-ooonana-6.18.37-3'
assert_contains "$workflow" 'bc30e38e0ff539ac3b573a03a15c763ee49c072224e2d4620ba2e2be910065a3'

gitlab_ci="$(<"$GITLAB_CI")"
assert_contains "$gitlab_ci" "workflow:"
assert_contains "$gitlab_ci" "ci-smoke:"
assert_contains "$gitlab_ci" "PACKAGE_SET: \"both\""
assert_contains "$gitlab_ci" "PACKAGE_PROFILE: \"\""
assert_contains "$gitlab_ci" "deploy-package-repo:"
assert_contains "$gitlab_ci" "pages: true"
assert_contains "$gitlab_ci" "public"
assert_contains "$gitlab_ci" "CI_PAGES_URL"
assert_contains "$gitlab_ci" "OOONANA_PAGES_REPO_URL"
assert_contains "$gitlab_ci" "OOONANA_PAGES_MAX_BYTES"
assert_contains "$gitlab_ci" "scripts/build-package-repo.sh"
assert_contains "$gitlab_ci" '--repo-name "$OOONANA_REPO_NAME"'
assert_contains "$gitlab_ci" "ooonana update"
assert_contains "$gitlab_ci" "ooonana upgrade"
assert_contains "$gitlab_ci" "OOONANA_REPO_SIGN_KEY_B64"
assert_contains "$gitlab_ci" "OOONANA_REPO_PUBLIC_KEY_B64"
assert_contains "$gitlab_ci" "OOONANA_KERNEL_VERSION"
assert_contains "$gitlab_ci" "OOONANA_OPENVINO_CHAT_VERSION"
assert_contains "$gitlab_ci" "OOONANA_KERNEL_PACKAGE_URL"
assert_contains "$gitlab_ci" "OOONANA_KERNEL_PACKAGE_SHA256"
assert_contains "$gitlab_ci" 'OOONANA_KERNEL_VERSION: "6.18.37-3"'
assert_contains "$gitlab_ci" 'vmlinuz-ooonana-6.18.37-3'
assert_contains "$gitlab_ci" 'bc30e38e0ff539ac3b573a03a15c763ee49c072224e2d4620ba2e2be910065a3'
assert_contains "$gitlab_ci" "--kernel-url"
assert_contains "$gitlab_ci" "--kernel-sha256"
assert_contains "$gitlab_ci" "--kernel-version"
assert_contains "$gitlab_ci" "configs/packages/ooonana-cloud.list"
assert_contains "$gitlab_ci" "configs/packages/full-i3.list"
assert_contains "$gitlab_ci" "configs/packages/both.list"

builder_help="$(bash "$BUILDER" --help)"
assert_contains "$builder_help" "Build an Ooonana package repo"
assert_contains "$builder_help" "--cloud-url URL"
assert_contains "$builder_help" "--full-i3"
assert_contains "$builder_help" "--sign-key PATH"
assert_contains "$builder_help" "--public-key PATH"
assert_contains "$builder_help" "--kernel PATH"
assert_contains "$builder_help" "--kernel-url URL"
assert_contains "$builder_help" "--kernel-sha256 SHA256"
assert_contains "$builder_help" "--core-version VER"
assert_contains "$builder_help" "--openvino-version VER"
assert_contains "$builder_help" "--devicechat-version VER"
assert_contains "$builder_help" "--bunanachat-version VER"
assert_contains "$builder_help" "--wine-version VER"
builder_dry="$(OOONANA_BUNANACHAT_LINUX_SOURCE=/nonexistent/ooonana-bunanachat-test bash "$BUILDER" --dry-run --package-profile "$CLOUD_PROFILE" --repo-url file:///apk --cloud-url https://example.test/ooonana nano vim)"
assert_contains "$builder_dry" "packages: nano bash curl wget ca-certificates ca-certificates-bundle openssl python3 bubblewrap xz nodejs flatpak vim"
assert_contains "$builder_dry" "cloud: cloud https://example.test/ooonana"
assert_contains "$builder_dry" "scripts/import-apk-package.sh"
assert_contains "$builder_dry" "scripts/build-ooonana-core-package.sh"
assert_contains "$builder_dry" "scripts/build-openvino-chat-package.sh"
assert_contains "$builder_dry" "scripts/build-devicechat-package.sh"
assert_contains "$builder_dry" "bunanachat: skipped"
assert_contains "$builder_dry" "scripts/build-wine-compat-package.sh"
builder_kernel_dry="$(bash "$BUILDER" --dry-run --package-profile "$CLOUD_PROFILE" --kernel-url https://example.test/vmlinuz --kernel-sha256 0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef --kernel-version 9.9.9 nano)"
assert_contains "$builder_kernel_dry" "kernel-url: https://example.test/vmlinuz"
assert_contains "$builder_kernel_dry" "kernel-sha256: 0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
assert_contains "$builder_kernel_dry" "scripts/build-kernel-package.sh"
assert_contains "$builder_kernel_dry" "--version 9.9.9"
kernel_builder_help="$(bash "$KERNEL_PACKAGER" --help)"
assert_contains "$kernel_builder_help" "Build an Ooonana kernel package"
assert_contains "$kernel_builder_help" "--kernel PATH_OR_URL"
assert_contains "$kernel_builder_help" "--sha256 SHA256"
if bash "$KERNEL_PACKAGER" --dry-run --kernel https://example.test/vmlinuz >/dev/null 2>&1; then
  fail "remote kernel package accepted without SHA-256"
fi
kernel_builder_dry="$(bash "$KERNEL_PACKAGER" --dry-run --kernel /tmp/vmlinuz --out-dir /tmp/repo --version 9.9.9)"
assert_contains "$kernel_builder_dry" "id: ooonana-kernel"
assert_contains "$kernel_builder_dry" "version: 9.9.9"
core_builder_dry="$(bash "$CORE_PACKAGER" --dry-run --out-dir /tmp/repo --version 0.8.1)"
assert_contains "$core_builder_dry" "id: ooonana-core"
assert_contains "$core_builder_dry" "runtime-id: ooonana-core-runtime"
assert_contains "$core_builder_dry" "version: 0.8.1"
openvino_builder_dry="$(bash "$OPENVINO_PACKAGER" --dry-run --out-dir /tmp/repo --version 0.1.7)"
assert_contains "$openvino_builder_dry" "id: openvino-chat"
assert_contains "$openvino_builder_dry" "version: 0.1.7"
devicechat_builder_dry="$(bash "$DEVICECHAT_PACKAGER" --dry-run --out-dir /tmp/repo)"
assert_contains "$devicechat_builder_dry" "id: devicechat"
wine_builder_dry="$(bash "$WINE_PACKAGER" --dry-run --out-dir /tmp/repo)"
assert_contains "$wine_builder_dry" "id: wine"
cli_dry="$(OOONANA_SOURCE_ROOT="$ROOT" "$ROOT/packages/ooonana/usr/bin/ooonana" repo build --dry-run --package-profile "$CLOUD_PROFILE" nano)"
assert_contains "$cli_dry" "packages: nano bash curl wget ca-certificates ca-certificates-bundle openssl python3 bubblewrap xz nodejs flatpak"

tmp="$(mktemp -d)"
trap 'if [[ "${OOONANA_TEST_KEEP_TMP:-0}" = 1 ]]; then printf "Fixture retained: %s\n" "$tmp"; else rm -rf "$tmp"; fi' EXIT
fake_npm="$tmp/npm"
cat > "$fake_npm" <<'EOF'
#!/bin/sh
prefix=""
while [ "$#" -gt 0 ]; do
  case "$1" in
    --prefix) prefix="$2"; shift 2 ;;
    *) shift ;;
  esac
done
[ -n "$prefix" ] || exit 2
mkdir -p "$prefix/node_modules"
printf 'test\n' > "$prefix/node_modules/.ooonana-test"
EOF
chmod +x "$fake_npm"
stub="$tmp/import-stub.sh"
cat > "$stub" <<'EOF'
#!/bin/sh
out=""
packages=""
while [ "$#" -gt 0 ]; do
  case "$1" in
    --out-dir) out="$2"; shift 2 ;;
    --repo-url) shift 2 ;;
    --packages) packages="$packages $2"; shift 2 ;;
    --no-index) shift ;;
    *) packages="$packages $1"; shift ;;
  esac
done
mkdir -p "$out"
cat > "$out/nano.pkg" <<'PKG'
OOONANA_PKG_ID="nano"
OOONANA_PKG_VERSION="1.0"
OOONANA_PKG_SUMMARY="nano"
PKG
cat > "$out/dbus-daemon-launch-helper.pkg" <<'PKG'
OOONANA_PKG_ID="dbus-daemon-launch-helper"
OOONANA_PKG_VERSION="1.0"
OOONANA_PKG_KIND="profile"
OOONANA_PKG_SUMMARY="D-Bus activation helper"
OOONANA_PKG_DEPS=""
OOONANA_PKG_ARCHIVE=""
OOONANA_PKG_SHA256=""
PKG
for package in bubblewrap xz curl ca-certificates coreutils nodejs flatpak openssl elogind polkit-elogind musl $packages; do
  cat > "$out/$package.pkg" <<PKG
OOONANA_PKG_ID="$package"
OOONANA_PKG_VERSION="1.0"
OOONANA_PKG_KIND="profile"
OOONANA_PKG_SUMMARY="$package"
OOONANA_PKG_DEPS=""
OOONANA_PKG_ARCHIVE=""
OOONANA_PKG_SHA256=""
PKG
done
mkdir -p "$out/.fixture-glib/usr/bin" "$out/archives"
printf '#!/bin/sh\nexit 0\n' > "$out/.fixture-glib/usr/bin/gdbus"
chmod 0755 "$out/.fixture-glib/usr/bin/gdbus"
tar -czf "$out/archives/glib-1.0.tar.gz" -C "$out/.fixture-glib" .
cat > "$out/glib.pkg" <<PKG
OOONANA_PKG_ID="glib"
OOONANA_PKG_VERSION="1.0"
OOONANA_PKG_KIND="archive"
OOONANA_PKG_SUMMARY="GLib fixture with gdbus executable"
OOONANA_PKG_DEPS=""
OOONANA_PKG_ARCHIVE="archives/glib-1.0.tar.gz"
OOONANA_PKG_SHA256="$(sha256sum "$out/archives/glib-1.0.tar.gz" | awk '{print $1}')"
PKG
"$OOONANA_TEST_ROOT/packages/ooonana/usr/bin/ooonana" repo index "$out" >/dev/null
EOF
chmod +x "$stub"
OOONANA_TEST_ROOT="$ROOT" OOONANA_IMPORT_APK_SCRIPT="$stub" \
  OOONANA_DEVICECHAT_NPM="$fake_npm" \
  OOONANA_BUNANACHAT_LINUX_SOURCE="$tmp/missing-bunanachat" \
  OOONANA_OONANA_CHAT_WINDOWS_SOURCE="$tmp/missing.exe" bash "$BUILDER" \
  --out-dir "$tmp/repo" \
  --package-profile /dev/null \
  --packages nano \
  --cloud-url https://example.test/repo \
  --clean >/dev/null
[[ -f "$tmp/repo/nano.pkg" ]] || fail "builder did not run importer"
[[ -f "$tmp/repo/base.pkg" ]] || fail "builder missing scratch base metadata"
[[ -f "$tmp/repo/ooonana-core.pkg" ]] || fail "builder missing core meta package"
[[ -f "$tmp/repo/ooonana-core-runtime.pkg" ]] || fail "builder missing core runtime package"
[[ -f "$tmp/repo/openvino-chat.pkg" ]] || fail "builder missing OpenVINO Chat package"
[[ -f "$tmp/repo/archives/openvino-chat-0.2.1.tar.gz" ]] || fail "builder missing OpenVINO Chat archive"
[[ -f "$tmp/repo/devicechat.pkg" ]] || fail "builder missing DeviceChat package"
[[ -f "$tmp/repo/wine.pkg" ]] || fail "builder missing Wine package"
[[ -f "$tmp/repo/firefox.pkg" ]] || fail "builder missing Firefox setup package"
while IFS= read -r package; do
  package="${package%%#*}"
  [[ -n "$package" ]] || continue
  [[ -f "$tmp/repo/$package.pkg" ]] || fail "builder missing optional package: $package"
done < "$ROOT/configs/packages/common-tools.list"
assert_contains "$(<"$tmp/repo/ooonana-core.pkg")" 'OOONANA_PKG_DEPS="ooonana-core-runtime"'
core_runtime_deps="$( (source "$tmp/repo/ooonana-core-runtime.pkg"; printf ' %s ' "$OOONANA_PKG_DEPS") )"
for dependency in dbus-daemon-launch-helper openssl glib lsblk findmnt blkid losetup mount umount coreutils elogind polkit-elogind fastfetch; do
  assert_contains "$core_runtime_deps" " $dependency "
done
assert_contains "$(<"$tmp/repo/ooonana-core.pkg")" 'OOONANA_PKG_ARCHIVE=""'
core_runtime_archive="$(find "$tmp/repo/archives" -maxdepth 1 -name 'ooonana-core-runtime-*.tar.gz' -print -quit)"
[[ -f "$core_runtime_archive" ]] || fail "builder missing core runtime archive"
core_archive_files="$(tar -tzf "$core_runtime_archive")"
[[ "$core_archive_files" != *'__pycache__'* ]] || fail "core runtime contains Python cache"
[[ "$core_archive_files" != *'.pyc'* ]] || fail "core runtime contains Python bytecode"
[[ "$(tar -tvzf "$core_runtime_archive" ./var/tmp/ | awk 'NR == 1 {print $1}')" == "drwxrwxrwt" ]] ||
  fail "core runtime missing sticky /var/tmp"
tar -tzf "$core_runtime_archive" | grep 'var/lib/ooonana/packages/files/ooonana-core.list' >/dev/null || fail "core runtime missing legacy manifest guard"
tar -tzf "$core_runtime_archive" | grep './usr/bin/ooonana-audio-start' >/dev/null || fail "core runtime missing audio session helper"
tar -tzf "$core_runtime_archive" | grep './usr/bin/ooonana-game-launch' >/dev/null || fail "core runtime missing game launcher"
tar -tzf "$core_runtime_archive" | grep './usr/bin/ooonana-memory' >/dev/null || fail "core runtime missing memory helper"
tar -tzf "$core_runtime_archive" | grep './etc/init.d/rcS' >/dev/null || fail "core runtime missing boot memory policy"
tar -tzf "$core_runtime_archive" | grep './usr/bin/start-ooonana-i3' >/dev/null || fail "core runtime missing WSL nested launcher"
# Drain tar output: grep -q can close early and make pipefail report SIGPIPE
# even when the required runtime content exists.
tar -xOzf "$core_runtime_archive" ./usr/bin/start-ooonana-i3 | grep -F 'Xephyr' >/dev/null || fail "core runtime missing nested display support"
tar -xOzf "$core_runtime_archive" ./usr/share/icons/OoonanaTailless/cursors/left_ptr | python3 -c 'import sys; raise SystemExit(not sys.stdin.buffer.read().startswith(b"Xcur"))' || fail "core runtime missing tailless cursor"
core_version="$(sh "$ROOT/packages/ooonana/usr/bin/ooonana" version | awk '{print $2}')"
tar -xOzf "$core_runtime_archive" ./var/lib/ooonana/packages/installed/ooonana-core.pkg |
  cmp -s "$tmp/repo/ooonana-core.pkg" - || fail "runtime would overwrite installed Core with stale factory metadata"
tar -xOzf "$core_runtime_archive" ./etc/os-release | grep -F "PRETTY_NAME=\"Ooonana OS $core_version\"" >/dev/null || fail "core runtime OS release stale"
tar -xOzf "$core_runtime_archive" ./etc/ooonana/sources.d/extras1.repo |
  cmp -s "$ROOT/packages/ooonana/etc/ooonana/sources.d/extras1.repo" - || fail "core runtime missing signed extras source"
tar -tzf "$core_runtime_archive" ./etc/ooonana/trusted-keys/repository-20261002.pub >/dev/null ||
  fail "core runtime missing the extras trust key"
tar -tzf "$core_runtime_archive" | grep './usr/lib/ooonana/ui/task_manager_app.py' >/dev/null || fail "core runtime missing task manager"
for native_file in usr/bin/ooonana-panel-start usr/bin/ooonana-notifications usr/bin/ooonana-notification-status usr/bin/ooonana-wallpaper-fit usr/bin/ooonana-shell usr/bin/ooonana-controls usr/lib/ooonana/ui/notifications_app.py usr/lib/ooonana/ui/shell_flyout.py usr/lib/ooonana/ui/shell_client.py usr/lib/ooonana/ui/shell_pointer.py; do
  [[ "$core_archive_files" == *"./$native_file"* ]] || fail "core runtime missing $native_file"
done
[[ "$core_archive_files" != *'WindowsCursorConceptPersonal'* ]] || fail "public core includes private cursor theme"
tar -xOzf "$core_runtime_archive" ./etc/gtk-3.0/settings.ini | grep -F 'gtk-cursor-theme-size=19' >/dev/null || fail "core cursor size stale"
tar -xOzf "$core_runtime_archive" ./etc/ooonana/polybar.ini | grep -F 'modules-center = ai' >/dev/null || fail "core panel center stale"
tar -tzf "$core_runtime_archive" | grep './usr/share/ooonana/wallpapers/ooonana-notes.jpg' >/dev/null || fail "core runtime missing Notes wallpaper"
tar -tzf "$core_runtime_archive" | grep './usr/share/ooonana/wallpapers/ooonana-desktop-0.9.png' >/dev/null || fail "core runtime missing 0.9 wallpaper"
tar -tzf "$core_runtime_archive" | grep './etc/gtk-3.0/settings.ini' >/dev/null || fail "core runtime missing GTK window controls"
[[ "$(tar -tvzf "$core_runtime_archive" ./usr/bin/ooonana-game-launch | awk '{print $1}')" == "-rwxr-xr-x" ]] ||
  fail "core runtime game launcher is not executable"
[[ "$(tar -tvzf "$core_runtime_archive" ./usr/lib/ooonana/oonana_game.py | awk '{print $1}')" == "-rwxr-xr-x" ]] ||
  fail "core runtime Python game is not executable"
tar -tzf "$core_runtime_archive" | grep './usr/bin/which' >/dev/null || fail "core runtime missing which helper"
tar -tzf "$core_runtime_archive" | grep './usr/bin/strings' >/dev/null || fail "core runtime missing strings helper"
tar -tzf "$core_runtime_archive" | grep './usr/bin/hsetroot' >/dev/null || fail "core runtime missing wallpaper renderer"
tar -tzf "$core_runtime_archive" | grep './usr/bin/ooonana-wallpaper' >/dev/null || fail "core runtime missing wallpaper settings"
tar -tzf "$core_runtime_archive" | grep './usr/bin/ooonana-theme-env' >/dev/null || fail "core runtime missing desktop theme helper"
for appearance in Dark Light; do
  palette="usr/share/qtermwidget6/color-schemes/Ooonana$appearance.colorscheme"
  tar -xOzf "$core_runtime_archive" "./$palette" | cmp -s "$ROOT/packages/ooonana/$palette" - || fail "core Qt terminal palette differs from source"
done
tar -tzf "$core_runtime_archive" | grep './usr/bin/ooonana-wifi-panel' >/dev/null || fail "core runtime missing generated Wi-Fi helper"
tar -tzf "$core_runtime_archive" | grep './etc/ooonana/polybar.ini' >/dev/null || fail "core runtime missing generated panel config"
tar -tzf "$core_runtime_archive" | grep './etc/i3/config' >/dev/null || fail "core runtime missing updated i3 config"
tar -tzf "$core_runtime_archive" | grep './etc/profile.d/00-ooonana-locale.sh' >/dev/null || fail "core runtime missing UTF-8 locale profile"
[[ -f "$tmp/repo/index.tsv" ]] || fail "builder missing index"
core_upgrade_root="$tmp/core-upgrade-root"
core_upgrade_state="$core_upgrade_root/var/lib/ooonana/packages"
mkdir -p "$core_upgrade_root/usr/bin" "$core_upgrade_state/installed" "$core_upgrade_state/files"
printf 'old core\n' > "$core_upgrade_root/usr/bin/ooonana"
printf 'usr/bin/ooonana\n' > "$core_upgrade_state/files/ooonana-core.list"
cat > "$core_upgrade_state/installed/ooonana-core.pkg" <<'EOF'
OOONANA_PKG_ID="ooonana-core"
OOONANA_PKG_VERSION="0.8.1"
OOONANA_PKG_KIND="archive"
OOONANA_PKG_SUMMARY="Legacy Ooonana core"
OOONANA_PKG_DEPS=""
OOONANA_PKG_ARCHIVE="archives/ooonana-core-0.8.1.tar.gz"
OOONANA_PKG_SHA256="legacy"
EOF
core_upgrade="$(umask 077; OOONANA_REPO_DIR="$tmp/repo" \
  OOONANA_CACHE_DIR="$tmp/core-upgrade-cache" \
  OOONANA_SOURCES_DIR="$tmp/empty-sources" \
  OOONANA_ROOT="$core_upgrade_root" \
  "$ROOT/packages/ooonana/usr/bin/ooonana" upgrade --allow-major ooonana-core)"
assert_contains "$core_upgrade" "installed ooonana-core-runtime"
assert_contains "$core_upgrade" "upgraded ooonana-core 0.8.1"
assert_contains "$core_upgrade" "OOONANA_CORE_META_HEALTHCHECK_OK"
cmp -s "$core_upgrade_root/etc/ooonana/sources.d/extras1.repo" \
  "$ROOT/packages/ooonana/etc/ooonana/sources.d/extras1.repo" || fail "upgrade did not enroll signed extras source"
[[ "$(stat -c %a "$core_upgrade_root/var/tmp")" == 1777 ]] || fail "upgrade failed to create sticky /var/tmp"
chmod 0700 "$core_upgrade_root/var/tmp"
if OOONANA_ROOT="$core_upgrade_root" OOONANA_PKG_VERSION="$core_version" \
  sh "$tmp/repo/hooks/ooonana-core-runtime.healthcheck" >"$tmp/bad-tmp-health.log" 2>&1; then
  fail "core healthcheck accepted unsafe /var/tmp"
fi
assert_contains "$(<"$tmp/bad-tmp-health.log")" '/var/tmp missing or unsafe permissions'
chmod 1777 "$core_upgrade_root/var/tmp"
[[ -f "$core_upgrade_state/files/ooonana-core.list" && ! -s "$core_upgrade_state/files/ooonana-core.list" ]] ||
  fail "core migration removed empty legacy manifest guard"
[[ -x "$core_upgrade_root/usr/bin/ooonana" ]] || fail "core migration removed upgraded CLI"
[[ -x "$core_upgrade_root/usr/bin/fastfetch" && -s "$core_upgrade_root/usr/share/fastfetch/ooonana.txt" ]] ||
  fail "core upgrade did not install native Fastfetch and artwork"
assert_contains "$(<"$core_upgrade_root/etc/xdg/fastfetch/config.jsonc")" "/var/lib/ooonana/packages/installed"
assert_contains "$(OOONANA_ROOT="$core_upgrade_root" "$core_upgrade_root/usr/bin/ooonana" version)" "ooonana $core_version"
# A runtime-only repair must restore the matching bundle record, and a normal
# upgrade must run both health checks even when the runtime is listed first.
core_command() {
  OOONANA_REPO_DIR="$tmp/repo" OOONANA_CACHE_DIR="$tmp/core-upgrade-cache" \
    OOONANA_SOURCES_DIR="$tmp/empty-sources" OOONANA_ROOT="$core_upgrade_root" \
    "$ROOT/packages/ooonana/usr/bin/ooonana" "$@"
}
core_command fix --reinstall ooonana-core-runtime >"$tmp/runtime-repair.log"
cmp -s "$tmp/repo/ooonana-core.pkg" "$core_upgrade_state/installed/ooonana-core.pkg" ||
  fail "runtime repair did not preserve matched Core bundle metadata"
for order in "ooonana-core-runtime ooonana-core" "ooonana-core ooonana-core-runtime"; do
  for pkg in ooonana-core ooonana-core-runtime; do
    sed -i 's/^OOONANA_PKG_VERSION=.*/OOONANA_PKG_VERSION="0.10.0"/' "$core_upgrade_state/installed/$pkg.pkg"
  done
  read -r -a targets <<< "$order"
  paired_upgrade="$(core_command upgrade -y "${targets[@]}")"
  assert_contains "$paired_upgrade" "OOONANA_CORE_HEALTHCHECK_OK"
  assert_contains "$paired_upgrade" "OOONANA_CORE_META_HEALTHCHECK_OK"
  for pkg in ooonana-core ooonana-core-runtime; do
    cmp -s "$tmp/repo/$pkg.pkg" "$core_upgrade_state/installed/$pkg.pkg" || fail "stale $pkg after upgrade"
  done
done
assert_contains "$(<"$tmp/repo/cloud.repo")" 'OOONANA_REPO_URI="https://example.test/repo"'
assert_contains "$(<"$tmp/repo/README.txt")" "ooonana update"

full_stub="$tmp/import-full-stub.sh"
cat > "$full_stub" <<'EOF'
#!/bin/sh
out=""
while [ "$#" -gt 0 ]; do
  case "$1" in
    --out-dir) out="$2"; shift 2 ;;
    --repo-url|--packages) shift 2 ;;
    *) shift ;;
  esac
done
mkdir -p "$out"
cat > "$out/full-i3.pkg" <<'PKG'
OOONANA_PKG_ID="full-i3"
OOONANA_PKG_VERSION="1.0"
OOONANA_PKG_KIND="profile"
OOONANA_PKG_SUMMARY="full i3"
OOONANA_PKG_DEPS="base"
OOONANA_PKG_ARCHIVE=""
OOONANA_PKG_SHA256=""
PKG
cat > "$out/dbus-daemon-launch-helper.pkg" <<'PKG'
OOONANA_PKG_ID="dbus-daemon-launch-helper"
OOONANA_PKG_VERSION="1.0"
OOONANA_PKG_KIND="profile"
OOONANA_PKG_SUMMARY="D-Bus activation helper"
OOONANA_PKG_DEPS=""
OOONANA_PKG_ARCHIVE=""
OOONANA_PKG_SHA256=""
PKG
EOF
chmod +x "$full_stub"
OOONANA_TEST_ROOT="$ROOT" OOONANA_IMPORT_I3_SCRIPT="$full_stub" \
  OOONANA_IMPORT_APK_SCRIPT="$stub" OOONANA_DEVICECHAT_NPM="$fake_npm" \
  OOONANA_BUNANACHAT_LINUX_SOURCE="$tmp/missing-bunanachat" \
  OOONANA_OONANA_CHAT_WINDOWS_SOURCE="$tmp/missing.exe" bash "$BUILDER" \
  --out-dir "$tmp/full-repo" \
  --package-profile /dev/null \
  --packages nano \
  --full-i3 \
  --clean >/dev/null
[[ -f "$tmp/full-repo/base.pkg" ]] || fail "full repo missing base dependency"
OOONANA_REPO_DIR="$tmp/full-repo" \
  OOONANA_SOURCES_DIR="$tmp/empty-sources" \
  OOONANA_STATE_DIR="$tmp/full-state" \
  OOONANA_CACHE_DIR="$tmp/full-cache" \
  "$ROOT/packages/ooonana/usr/bin/ooonana" install full-i3 --dry-run >/dev/null ||
  fail "full repo dependency closure is broken"

# Reusing a signed mutable stage must refresh its signature BEFORE the manager
# checks closure. Previously the unsigned reindex retained a stale signature.
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:1024 -out "$tmp/fixture-sign.key" >/dev/null 2>&1
openssl pkey -in "$tmp/fixture-sign.key" -pubout -out "$tmp/full-repo/repo.pub" >/dev/null 2>&1
OUT_DIR="$tmp/full-repo"
SIGN_KEY="$tmp/fixture-sign.key"
source "$ROOT/scripts/lib/common.sh"
eval "$(sed -n '/^index_verified_repo() {$/,/^}$/p' "$BUILDER")"
index_verified_repo
printf '# refreshed package metadata\n' >> "$OUT_DIR/base.pkg"
index_verified_repo
eval "$(sed -n '/^verify_repo_profile() {$/,/^}$/p' "$BUILDER")"
verify_repo_profile full-i3
before_sums="$(sha256sum "$OUT_DIR/SHA256SUMS" "$OUT_DIR/SHA256SUMS.sig")"
if (SIGN_KEY=""; index_verified_repo) >/dev/null 2>&1; then
  fail "signed reindex accepted missing signing key"
fi
[[ "$(sha256sum "$OUT_DIR/SHA256SUMS" "$OUT_DIR/SHA256SUMS.sig")" == "$before_sums" ]] ||
  fail "missing-key refusal changed signed index"
if bash "$BUILDER" --out-dir "$OUT_DIR" --package-profile /dev/null --packages nano >/dev/null 2>&1; then
  fail "factory accepted signed-stage refresh without key"
fi
[[ "$(sha256sum "$OUT_DIR/SHA256SUMS" "$OUT_DIR/SHA256SUMS.sig")" == "$before_sums" ]] ||
  fail "factory missing-key refusal changed signed stage"
SIGN_KEY=""

printf 'kernel-test\n' > "$tmp/vmlinuz"
kernel_sha256="$(sha256sum "$tmp/vmlinuz" | awk '{print $1}')"
bash "$KERNEL_PACKAGER" \
  --out-dir "$tmp/kernel-repo" \
  --kernel "$tmp/vmlinuz" \
  --sha256 "$kernel_sha256" \
  --version 9.9.9 >/dev/null
[[ -f "$tmp/kernel-repo/ooonana-kernel.pkg" ]] || fail "kernel package missing"
[[ -f "$tmp/kernel-repo/archives/ooonana-kernel-9.9.9.tar.gz" ]] || fail "kernel archive missing"
assert_contains "$(<"$tmp/kernel-repo/index.tsv")" $'ooonana-kernel\t9.9.9\tkernel'
tar -tzf "$tmp/kernel-repo/archives/ooonana-kernel-9.9.9.tar.gz" | grep -F 'boot/vmlinuz' >/dev/null || fail "kernel archive missing /boot/vmlinuz"
if bash "$KERNEL_PACKAGER" --out-dir "$tmp/bad-kernel-repo" --kernel "$tmp/vmlinuz" \
  --sha256 0000000000000000000000000000000000000000000000000000000000000000 >/dev/null 2>&1; then
  fail "kernel package accepted mismatched SHA-256"
fi

OOONANA_TEST_ROOT="$ROOT" OOONANA_IMPORT_APK_SCRIPT="$stub" \
  OOONANA_DEVICECHAT_NPM="$fake_npm" \
  OOONANA_BUNANACHAT_LINUX_SOURCE="$tmp/missing-bunanachat" \
  OOONANA_OONANA_CHAT_WINDOWS_SOURCE="$tmp/missing.exe" bash "$BUILDER" \
  --out-dir "$tmp/repo-with-kernel" \
  --package-profile /dev/null \
  --packages nano \
  --kernel "$tmp/vmlinuz" \
  --kernel-version 9.9.9 \
  --clean >/dev/null
[[ -f "$tmp/repo-with-kernel/ooonana-kernel.pkg" ]] || fail "builder did not add kernel package"
assert_contains "$(<"$tmp/repo-with-kernel/index.tsv")" $'ooonana-kernel\t9.9.9\tkernel'

r2_help="$(bash "$R2_PUBLISHER" --help)"
assert_contains "$r2_help" "Publish an Ooonana package repo directory to Cloudflare R2"
assert_contains "$r2_help" "--repo-dir DIR"
assert_contains "$r2_help" "--bucket BUCKET"
assert_contains "$r2_help" "--public-url URL"
r2_dry="$(R2_ACCESS_KEY_ID=test-key R2_SECRET_ACCESS_KEY=test-secret CLOUDFLARE_ACCOUNT_ID=abc123 bash "$R2_PUBLISHER" \
  --repo-dir "$tmp/repo" \
  --bucket ooonana-packages \
  --prefix packages-latest \
  --public-url https://packages.example.test/packages-latest \
  --source-file "$tmp/r2.repo" \
  --dry-run)"
assert_contains "$r2_dry" "aws s3 sync"
assert_contains "$r2_dry" "https://abc123.r2.cloudflarestorage.com"
assert_contains "$r2_dry" "s3://ooonana-packages/packages-latest/"
assert_contains "$r2_dry" "https://packages.example.test/packages-latest"
assert_contains "$(<"$tmp/r2.repo")" 'OOONANA_REPO_NAME="r2"'
assert_contains "$(<"$tmp/r2.repo")" 'OOONANA_REPO_URI="https://packages.example.test/packages-latest"'

i3_importer="$(<"$ROOT/scripts/import-i3-package-set.sh")"
assert_contains "$i3_importer" "configs/packages/full-i3.list"
assert_contains "$i3_importer" '$(ooonana_alpine_branch)/community/x86_64'
assert_contains "$full_i3_profile" "xf86-video-vesa"
assert_contains "$full_i3_profile" "libxcb"
assert_contains "$full_i3_profile" "libxau"
assert_contains "$full_i3_profile" "libxdmcp"
assert_contains "$full_i3_profile" "xf86-video-fbdev"
assert_contains "$full_i3_profile" "eudev"
assert_contains "$full_i3_profile" "polybar"
assert_contains "$full_i3_profile" "geany"
assert_contains "$full_i3_profile" "maim"
assert_contains "$full_i3_profile" "ncmpcpp"
assert_contains "$full_i3_profile" "brightnessctl"
assert_contains "$full_i3_profile" "xrandr"

readme="$(<"$README")"
assert_contains "$readme" "Package Factory"
assert_contains "$readme" "scripts/build-package-repo.sh"
assert_contains "$readme" "scripts/import-apk-package.sh"
assert_contains "$readme" "scripts/build-kernel-package.sh"
assert_contains "$readme" "configs/packages/ooonana-cloud.list"
assert_contains "$readme" "configs/packages/ooonana-repo.list"
assert_contains "$readme" "configs/packages/both.list"
assert_contains "$readme" "ooonana get nano"
assert_contains "$readme" "GitHub Pages"
assert_contains "$readme" "GitLab Pages"
assert_contains "$readme" "Cloudflare R2"
assert_contains "$readme" "scripts/publish-r2-repo.sh"
assert_contains "$readme" "R2_ACCESS_KEY_ID"
assert_contains "$readme" "ooonana-package-repo.tar.gz"
assert_contains "$readme" "ooonana-kernel"

printf 'ok package-factory\n'
