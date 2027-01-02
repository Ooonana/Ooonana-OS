#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/scripts/lib/common.sh"
OUT_DIR=""
VERSION="$(sh "$ROOT/packages/ooonana/usr/bin/ooonana" version | awk '{print $2}')"
DRY_RUN=0

usage() {
  cat <<'USAGE'
Build the native Ooonana system update package.

Usage:
  scripts/build-ooonana-core-package.sh --out-dir PATH [options]

Options:
  --version VER  Package version (default: source Core version)
  --dry-run      Print resolved package details
  -h, --help     Show help
USAGE
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --out-dir) OUT_DIR="$2"; shift 2 ;;
    --version) VERSION="$2"; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) printf 'build-ooonana-core-package: unknown option: %s\n' "$1" >&2; exit 1 ;;
  esac
done

[[ -n "$OUT_DIR" ]] || { printf 'build-ooonana-core-package: --out-dir required\n' >&2; exit 1; }
[[ "$VERSION" =~ ^[0-9][0-9A-Za-z._+-]*$ ]] || { printf 'build-ooonana-core-package: bad version\n' >&2; exit 1; }

runtime_id="ooonana-core-runtime"
archive_rel="archives/$runtime_id-$VERSION.tar.gz"
archive="$OUT_DIR/$archive_rel"
metadata="$OUT_DIR/ooonana-core.pkg"
runtime_metadata="$OUT_DIR/$runtime_id.pkg"

if [[ "$DRY_RUN" -eq 1 ]]; then
  printf 'id: ooonana-core\nruntime-id: %s\nversion: %s\noverlay: %s\narchive: %s\n' \
    "$runtime_id" "$VERSION" "$ROOT/packages/ooonana" "$archive"
  exit 0
fi

command -v tar >/dev/null 2>&1 || { printf 'missing command: tar\n' >&2; exit 1; }
command -v sha256sum >/dev/null 2>&1 || { printf 'missing command: sha256sum\n' >&2; exit 1; }
[[ -x "$ROOT/packages/ooonana/usr/bin/ooonana" ]] || { printf 'missing Ooonana overlay\n' >&2; exit 1; }

extract_helper() {
  local marker="$1"
  local output="$2"
  local source_file="${3:-$ROOT/scripts/build-full-i3-rootfs.sh}"
  awk -v marker="$marker" '
    index($0, marker) { capture=1; next }
    capture && $0 == "EOF" { exit }
    capture { print }
  ' "$source_file" >"$output"
  [[ -s "$output" ]] || { printf 'missing generated helper: %s\n' "$marker" >&2; exit 1; }
  chmod 0755 "$output"
}

extract_config() {
  local marker="$1"
  local output="$2"
  awk -v marker="$marker" '
    index($0, marker) { capture=1; next }
    capture && $0 == "EOF" { exit }
    capture { print }
  ' "$ROOT/scripts/build-full-i3-rootfs.sh" >"$output"
  [[ -s "$output" ]] || { printf 'missing generated config: %s\n' "$marker" >&2; exit 1; }
  chmod 0644 "$output"
}

mkdir -p "$OUT_DIR/archives"
staging="$(mktemp -d)"
trap 'rm -rf "$staging"' EXIT
cp -a "$ROOT/packages/ooonana/." "$staging/"
sed -i "s/^VERSION=.*/VERSION=\"$VERSION\"/" "$staging/usr/bin/ooonana"
find "$staging" -type d -name __pycache__ -prune -exec rm -rf -- {} +
find "$staging" -type f \( -name '*.pyc' -o -name '*.pyo' \) -delete
find "$staging" -type d -exec chmod 0755 {} +
find "$staging" -type f -exec chmod 0644 {} +
find "$staging/usr/bin" "$staging/usr/sbin" -type f -exec chmod 0755 {} +
chmod 0755 "$staging/usr/lib/ooonana/oonana_game.py"
mkdir -p "$staging/etc/i3"
install -m 0644 "$ROOT/branding/i3/config" "$staging/etc/i3/config"
install -m 0644 "$ROOT/branding/i3/config" "$staging/etc/i3/config.keycodes"
install -D -m 0644 "$ROOT/branding/desktop-0.9.svg" "$staging/usr/share/ooonana/wallpapers/ooonana-desktop-0.9.svg"
install -D -m 0644 "$ROOT/branding/desktop-0.9.png" "$staging/usr/share/ooonana/wallpapers/ooonana-desktop-0.9.png"
install -D -m 0644 "$ROOT/branding/boot-mark.png" "$staging/usr/share/ooonana/boot-mark.png"
install -D -m 0644 "$ROOT/branding/grub-background.png" "$staging/usr/share/ooonana/grub-background.png"
for helper in \
  ooonana-theme-env ooonana-open ooonana-apps ooonana-run-admin \
  ooonana-browser ooonana-files ooonana-hardware-reprobe \
  ooonana-wireless-diagnose ooonana-service-repair ooonana-service-watchdog \
  ooonana-wifi ooonana-bluetooth ooonana-touchpad ooonana-rofi-wifi \
  ooonana-rofi-bluetooth ooonana-wifi-panel ooonana-wifi-status \
  ooonana-bluetooth-panel ooonana-bluetooth-status ooonana-rofi-brightness \
  ooonana-brightness-panel ooonana-audio-panel ooonana-audio-status \
  ooonana-battery-status ooonana-volume ooonana-rofi-power \
  ooonana-power-menu ooonana-screenshot ooonana-editor ooonana-processes \
  ooonana-ranger ooonana-brightness ooonana-brightness-status \
  ooonana-packages-app ooonana-packages ooonana-settings \
  ooonana-settings-launch ooonana-installer-gui ooonana-gui-installer \
  ooonana-install-wizard start-ooonana-i3 ooonana-i3-smoke-session ooonana-i3-session \
  ooonana-i3-installer-session; do
  extract_helper "ROOTFS/usr/bin/$helper" "$staging/usr/bin/$helper"
done
mkdir -p "$staging/etc/init.d"
extract_helper 'ROOTFS/etc/init.d/rcS' "$staging/etc/init.d/rcS"
mkdir -p "$staging/sbin"
extract_helper 'write_file "$ROOTFS/sbin/init"' "$staging/sbin/init" "$ROOT/scripts/build-scratch-rootfs.sh"
extract_helper 'write_file "$ROOTFS/etc/inittab"' "$staging/etc/inittab" "$ROOT/scripts/build-scratch-rootfs.sh"
chmod 0644 "$staging/etc/inittab"
cat > "$staging/etc/os-release" <<EOF
NAME="Ooonana OS"
ID=ooonana
PRETTY_NAME="Ooonana OS $VERSION"
VERSION="$VERSION"
VERSION_ID="$VERSION"
OOONANA_USERLAND_BASE="alpine-$(ooonana_alpine_branch)"
HOME_URL="https://github.com/Ooonana/Ooonana-OS"
SUPPORT_URL="https://github.com/Ooonana/Ooonana-OS/issues"
EOF

for config in \
  etc/NetworkManager/NetworkManager.conf \
  etc/bluetooth/main.conf \
  etc/X11/xorg.conf.d/10-ooonana-input.conf \
  etc/ooonana/xsettingsd.conf \
  etc/ooonana/polybar.ini \
  etc/ooonana/rofi.rasi \
  etc/ooonana/picom.conf \
  etc/ooonana/dunstrc; do
  mkdir -p "$staging/$(dirname "$config")"
  extract_config "ROOTFS/$config" "$staging/$config"
done
awk -f "$ROOT/scripts/lib/picom-wsl.awk" "$staging/etc/ooonana/picom.conf" >"$staging/etc/ooonana/picom-wsl-default.conf"
mkdir -p "$staging/var/lib/ooonana/packages/files"
mkdir -p "$staging/var/tmp"
chmod 1777 "$staging/var/tmp"
: > "$staging/var/lib/ooonana/packages/files/ooonana-core.list"
# Previous runtimes own this path and remove it during replacement. Ship
# the matching bundle record so a runtime-only reinstall cannot restore
# the factory archive record or lose the dependency on the runtime.
bundle="$staging/var/lib/ooonana/packages/installed/ooonana-core.pkg"
cat > "$bundle" <<EOF
OOONANA_PKG_ID="ooonana-core"
OOONANA_PKG_VERSION="$VERSION"
OOONANA_PKG_KIND="bundle"
OOONANA_PKG_SUMMARY="Ooonana OS native system update"
OOONANA_PKG_DEPS="$runtime_id"
OOONANA_PKG_ARCHIVE=""
OOONANA_PKG_SHA256=""
OOONANA_PKG_NOTES="Stable meta package for migration-safe native Ooonana updates"
EOF
ooonana_tar_gzip_atomic "$archive" --sort=name --mtime="@${SOURCE_DATE_EPOCH:-0}" --numeric-owner --owner=0 --group=0 \
  --pax-option=delete=atime,delete=ctime -C "$staging" -cf - .
archive_sha="$(sha256sum "$archive" | awk '{print $1}')"
mkdir -p "$OUT_DIR/hooks"
cat >"$OUT_DIR/hooks/$runtime_id.healthcheck" <<'CHECK'
#!/bin/sh
set -eu
prefix="${OOONANA_ROOT:-/}"
cli="${prefix%/}/usr/bin/ooonana"
[ -x "$cli" ] || { echo 'core healthcheck: CLI missing' >&2; exit 1; }
[ -d "${prefix%/}/var/tmp" ] && [ "$(stat -c %a "${prefix%/}/var/tmp")" = 1777 ] || {
  echo 'core healthcheck: /var/tmp missing or unsafe permissions' >&2; exit 1;
}
[ "$("$cli" version)" = "ooonana ${OOONANA_PKG_VERSION}" ]
for helper in ooonana-memory ooonana-panel-start ooonana-xsettings ooonana-lock ooonana-session ooonana-session-services ooonana-session-guard ooonana-input-method ooonana-tray ooonana-controls ooonana-shell ooonana-window-list ooonana-shutdown-cleanup ooonana-live-console ooonana-storage-watch ooonana-persistence start-ooonana-i3 ooonana-i3-session gzip gdbus; do
  [ -x "${prefix%/}/usr/bin/$helper" ] || { echo "core healthcheck: missing $helper" >&2; exit 1; }
done
for asset in usr/lib/ooonana/xsettings_session.py usr/lib/ooonana/legacy_gtk_style.py usr/lib/ooonana/lock_screen.py usr/lib/ooonana/lock_readiness.py \
  usr/lib/ooonana/ui/setup_app.py \
  usr/lib/ooonana/desktop_launch.py \
  usr/lib/ooonana/session_services.py etc/elogind/logind.conf.d/90-ooonana.conf \
  usr/lib/ooonana/session_control.py usr/lib/ooonana/input_method.py usr/share/ooonana/input-method-profile \
  usr/lib/ooonana/tray_model.py usr/lib/ooonana/tray_service.py usr/lib/ooonana/legacy_tray.py usr/lib/ooonana/ui/tray_app.py \
  usr/lib/ooonana/ui/shell_flyout.py usr/lib/ooonana/ui/shell_pointer.py usr/lib/ooonana/ui/shell_client.py \
  usr/lib/ooonana/ui/glass_blur.py etc/ooonana/picom-wsl-default.conf \
  usr/share/themes/OoonanaGlass/gtk-3.0/gtk.css usr/share/themes/OoonanaGlass/gtk-3.0/gtk-dark.css \
  usr/share/themes/OoonanaGraphite/gtk-3.0/gtk.css \
  usr/share/themes/OoonanaPaper/gtk-3.0/gtk.css \
  usr/share/themes/Ooonana/gtk-3.0/common.css; do
  [ -s "${prefix%/}/$asset" ] || { echo "core healthcheck: missing $asset" >&2; exit 1; }
done
[ -x "${prefix%/}/usr/bin/ooonana-setup" ] || { echo 'core healthcheck: missing setup command' >&2; exit 1; }
# Migrate only our known broken legacy helper layout. Custom PAM/shadow
# ownership/modes stay untouched; fresh linux-pam.ooonana1 carries this mode.
pam_helper="${prefix%/}/usr/sbin/unix_chkpwd"
shadow="${prefix%/}/etc/shadow"
if [ -f "$pam_helper" ] && [ ! -L "$pam_helper" ] && [ -f "$shadow" ] && [ ! -L "$shadow" ] &&
   [ "$(stat -c '%u:%g:%a' "$pam_helper")" = 0:0:2755 ] &&
   [ "$(stat -c '%u:%g:%a' "$shadow")" = 0:0:600 ]; then
  chmod 4755 "$pam_helper"
fi
# The 0.10.12.8 image did not have a runtime config baseline. Its first
# upgrade preserves even unmodified files. Adopt only a known factory file
# paired with the exact replacement from this signed runtime.
adopt_factory_file() {
  file="${prefix%/}/$1"
  candidate="$file.ooonana-new"
  [ -f "$file" ] && [ ! -L "$file" ] && [ -f "$candidate" ] && [ ! -L "$candidate" ] || return 0
  [ "$(sha256sum "$file" | cut -d' ' -f1)" = "$2" ] || return 0
  [ "$(sha256sum "$candidate" | cut -d' ' -f1)" = "$3" ] || return 0
  mv -f "$candidate" "$file"
  echo "Updated factory default /$1"
}
adopt_factory_file etc/profile.d/ooonana-shell.sh 2c97b1aad9425fe0829cf4056cc14fd06bfa1995a53d7f8a102a65a0920965f9 @PROFILE_SHA@
# Only migrate stock entries. Never replace installed getty or custom actions.
inittab="${prefix%/}/etc/inittab"
stock_console() {
  [ ! -e "${prefix%/}/etc/ooonana/system-mode" ] &&
    [ "$(grep -c '^tty1:' "$inittab" || true)" = 1 ] &&
    grep -Eq '^tty1::respawn:(/bin/sh -l|/usr/bin/ooonana-live-console)$' "$inittab"
}
if [ -f "$inittab" ] && [ ! -L "$inittab" ] &&
   grep -qx '::sysinit:/etc/init.d/rcS' "$inittab"; then
  if stock_console || grep -qx installed "${prefix%/}/etc/ooonana/system-mode" 2>/dev/null; then
    adopt_factory_file etc/init.d/rcS b4f769290f9ca6b50d74d05b725ce1101ea941e76f035e6907970ebd569d2d34 @RCS_SHA@
  fi
  if stock_console && grep -qx ': >/run/ooonana/desktop-pending' "${prefix%/}/etc/init.d/rcS"; then
    if grep -qx 'tty1::respawn:/bin/sh -l' "$inittab"; then
      sed -i 's|^tty1::respawn:/bin/sh -l$|tty1::respawn:/usr/bin/ooonana-live-console|' "$inittab"
    fi
    if [ "$(grep -c '^ttyS0:' "$inittab" || true)" = 1 ] && grep -qx 'ttyS0::respawn:/bin/sh' "$inittab"; then
      sed -i 's|^ttyS0::respawn:/bin/sh$|::once:/usr/bin/ooonana-live-console --serial|' "$inittab"
    fi
  fi
fi
if [ -f "$inittab" ] && [ ! -L "$inittab" ] &&
   [ "$(grep -c '^::shutdown:' "$inittab" || true)" = 1 ] &&
   grep -qx '::shutdown:/bin/umount -a -r' "$inittab"; then
  sed -i 's|^::shutdown:/bin/umount -a -r$|::shutdown:/usr/bin/ooonana-shutdown-cleanup --from-init|' "$inittab"
fi
# Bootstrap older installed CLIs that predate desktop cache triggers. New CLI
# transactions also refresh these caches on upgrade and rollback.
schemas="${prefix%/}/usr/share/glib-2.0/schemas"
if [ -f "$schemas/org.nemo.gschema.xml" ] && command -v glib-compile-schemas >/dev/null 2>&1; then
  glib-compile-schemas --strict "$schemas"
fi
if [ "$prefix" = / ] && [ -d /usr/lib/gio/modules ] && command -v gio-querymodules >/dev/null 2>&1; then
  gio-querymodules /usr/lib/gio/modules
fi
echo 'OOONANA_CORE_HEALTHCHECK_OK'
CHECK
sed -i -e "s/@PROFILE_SHA@/$(sha256sum "$staging/etc/profile.d/ooonana-shell.sh" | cut -d' ' -f1)/" \
  -e "s/@RCS_SHA@/$(sha256sum "$staging/etc/init.d/rcS" | cut -d' ' -f1)/" \
  "$OUT_DIR/hooks/$runtime_id.healthcheck"
chmod 0755 "$OUT_DIR/hooks/$runtime_id.healthcheck"
# Runtime resets legacy core ownership before bundle migration. Bundle
# replacement removes that empty manifest; recreate it for runtime checks.
cat >"$OUT_DIR/hooks/ooonana-core.healthcheck" <<'CHECK'
#!/bin/sh
set -eu
prefix="${OOONANA_ROOT:-/}"
state="${OOONANA_STATE_DIR:-${prefix%/}/var/lib/ooonana/packages}"
[ "$("${prefix%/}/usr/bin/ooonana" version)" = "ooonana ${OOONANA_PKG_VERSION}" ]
mkdir -p "$state/files"
: > "$state/files/ooonana-core.list"
echo 'OOONANA_CORE_META_HEALTHCHECK_OK'
CHECK
chmod 0755 "$OUT_DIR/hooks/ooonana-core.healthcheck"
cat > "$runtime_metadata" <<EOF
OOONANA_PKG_ID="$runtime_id"
OOONANA_PKG_VERSION="$VERSION"
OOONANA_PKG_KIND="archive"
OOONANA_PKG_REBOOT=1
OOONANA_PKG_SUMMARY="Ooonana OS native CLI, desktop apps, services, game, and defaults"
OOONANA_PKG_DEPS="dbus-daemon-launch-helper openssl glib libxscrnsaver fcitx5 fcitx5-hangul fcitx5-gtk3 fcitx5-qt lsblk findmnt blkid losetup mount umount coreutils elogind polkit-elogind fastfetch"
OOONANA_PKG_ARCHIVE="$archive_rel"
OOONANA_PKG_SHA256="$archive_sha"
OOONANA_PKG_NOTES="Native Ooonana system payload; archives download only during install or upgrade"
EOF
cp "$bundle" "$metadata"

printf 'built %s\nbuilt %s\n' "$runtime_metadata" "$metadata"
