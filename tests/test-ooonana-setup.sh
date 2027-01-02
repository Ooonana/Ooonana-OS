#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CLI="$ROOT/packages/ooonana/usr/bin/ooonana"
SETUP="$ROOT/packages/ooonana/usr/bin/ooonana-setup"

fail() {
  printf 'FAIL: %s\n' "$*" >&2
  exit 1
}

assert_contains() {
  local haystack="$1"
  local needle="$2"
  [[ "$haystack" == *"$needle"* ]] || fail "missing: $needle"
}

[[ -x "$SETUP" ]] || fail "missing executable setup command"
setup_src="$(<"$SETUP")"
assert_contains "$setup_src" '/usr/lib/ooonana/ui/setup_app.py'
assert_contains "$setup_src" 'exec "$@"'
assert_contains "$setup_src" "OOONANA_SETUP_GUI_OK"
assert_contains "$setup_src" "controls: account password network wifi theme zram disk-swap cloud-repo"
assert_contains "$setup_src" 'xterm -title "Ooonana Setup"'
assert_contains "$setup_src" 'OOONANA_THEME:-dark'
assert_contains "$setup_src" 'XTERM_BG="#101317"'
assert_contains "$setup_src" 'XTERM_BG="#f5f5f7"'
assert_contains "$setup_src" '-cr "$XTERM_CURSOR"'
assert_not_contains() {
  local haystack="$1"
  local needle="$2"
  [[ "$haystack" != *"$needle"* ]] || fail "unexpected: $needle"
}
assert_not_contains "$setup_src" 'XTERM_FONT_ARGS="-fa monospace -fs 10"'
assert_not_contains "$setup_src" '$XTERM_FONT_ARGS -title "Ooonana Setup"'

help="$("$SETUP" --help)"
assert_contains "$help" "Ooonana first-boot setup"
assert_contains "$help" "--first-boot"
assert_contains "$help" "--cloud-repo URI"
assert_contains "$help" "--network dhcp|static"
assert_contains "$help" "--interface DEVICE"
assert_contains "$help" "--user NAME"
assert_contains "$help" "--password"
assert_contains "$help" "--theme glass|dark|light"
assert_contains "$help" "--zram-percent N"
assert_contains "$help" "--disk-swap on|off"

cli_help="$("$CLI" help)"
assert_contains "$cli_help" "  setup - run first-boot setup"

dry="$("$CLI" setup --dry-run --user ryan --password --network dhcp --theme dark --zram-percent 75 --disk-swap off --cloud-repo https://example.test/repo --done)"
assert_contains "$dry" "would create user ryan"
assert_contains "$dry" "would set password for ryan"
assert_contains "$dry" "would configure dhcp network"
assert_contains "$dry" "would write theme dark"
assert_contains "$dry" "would configure zram 75% and installed disk swap off"
assert_contains "$dry" "would add cloud repo https://example.test/repo"
assert_contains "$dry" "would mark setup done"
assert_contains "$dry" "OOONANA_SETUP_OK"

default_dry="$("$CLI" setup --dry-run --user ryan --network dhcp --theme dark --done)"
assert_contains "$default_dry" "would add cloud repo https://ooonana.gitlab.io/ooonana-repo"
assert_contains "$default_dry" "OOONANA_SETUP_OK"

gui_dry="$("$SETUP" --gui --dry-run)"
assert_contains "$gui_dry" "native GTK setup gui"
assert_contains "$gui_dry" "controls: account password network wifi theme zram disk-swap cloud-repo"
assert_contains "$gui_dry" "OOONANA_SETUP_GUI_OK"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
rootfs="$tmp/root"
mkdir -p "$rootfs/etc/ooonana/sources.d" "$rootfs/etc/network" "$rootfs/etc" "$rootfs/var/lib/ooonana"
cat > "$rootfs/etc/passwd" <<'EOF'
root:x:0:0:root:/root:/bin/sh
EOF
cat > "$rootfs/etc/group" <<'EOF'
root:x:0:
EOF

real_run="$(OOONANA_ROOT="$rootfs" "$SETUP" \
  --user ryan \
  --network static \
  --interface enp2s0 \
  --address 10.0.2.15/24 \
  --gateway 10.0.2.2 \
  --dns 1.1.1.1,8.8.8.8 \
  --theme light \
  --zram-percent 75 \
  --disk-swap off \
  --cloud-repo http://127.0.0.1/repo \
  --done)"
assert_contains "$real_run" "user: ryan"
assert_contains "$real_run" "network: static"
assert_contains "$real_run" "theme: light"
assert_contains "$real_run" "memory: zram 75%, installed disk swap off"
assert_contains "$real_run" "cloud repo: http://127.0.0.1/repo"
assert_contains "$real_run" "OOONANA_SETUP_OK"

assert_contains "$(<"$rootfs/etc/passwd")" "ryan:x:1000:1000:Ooonana User:/home/ryan:/bin/sh"
assert_contains "$(<"$rootfs/etc/group")" "ryan:x:1000:"
[[ -d "$rootfs/home/ryan" ]] || fail "missing user home"
assert_contains "$(<"$rootfs/etc/network/interfaces")" "iface enp2s0 inet static"
assert_contains "$(<"$rootfs/etc/network/interfaces")" "address 10.0.2.15/24"
assert_contains "$(<"$rootfs/etc/network/interfaces")" "gateway 10.0.2.2"
assert_contains "$(<"$rootfs/etc/network/interfaces")" "dns-nameservers 1.1.1.1 8.8.8.8"
assert_contains "$(<"$rootfs/etc/ooonana/network.conf")" 'OOONANA_NETWORK_INTERFACE="enp2s0"'
[[ "$(<"$rootfs/etc/ooonana/theme")" == "light" ]] || fail "wrong setup theme"
assert_contains "$(<"$rootfs/etc/ooonana/theme.conf")" 'OOONANA_THEME="light"'
assert_contains "$(<"$rootfs/etc/ooonana/memory.conf")" 'OOONANA_ZRAM_PERCENT=75'
assert_contains "$(<"$rootfs/etc/ooonana/memory.conf")" 'OOONANA_DISK_SWAP=off'
assert_contains "$(<"$rootfs/etc/ooonana/sources.d/cloud.repo")" 'OOONANA_REPO_NAME="cloud"'
assert_contains "$(<"$rootfs/etc/ooonana/sources.d/cloud.repo")" 'OOONANA_REPO_URI="http://127.0.0.1/repo"'
[[ -f "$rootfs/var/lib/ooonana/setup.done" ]] || fail "missing setup marker"

default_root="$tmp/default-root"
mkdir -p "$default_root/etc/ooonana/sources.d" "$default_root/etc/network" "$default_root/etc" "$default_root/var/lib/ooonana"
cat > "$default_root/etc/passwd" <<'EOF'
root:x:0:0:root:/root:/bin/sh
EOF
cat > "$default_root/etc/group" <<'EOF'
root:x:0:
EOF
default_run="$(OOONANA_ROOT="$default_root" "$SETUP" \
  --user ooonana \
  --network dhcp \
  --theme dark \
  --done)"
assert_contains "$default_run" "cloud repo: https://ooonana.gitlab.io/ooonana-repo"
assert_contains "$(<"$default_root/etc/ooonana/sources.d/cloud.repo")" 'OOONANA_REPO_NAME="cloud"'
assert_contains "$(<"$default_root/etc/ooonana/sources.d/cloud.repo")" 'OOONANA_REPO_URI="https://ooonana.gitlab.io/ooonana-repo"'

skip="$(OOONANA_ROOT="$rootfs" "$SETUP" --first-boot)"
assert_contains "$skip" "setup: already complete"

# The installer may already have selected a mirror with a verification key.
wizard_root="$tmp/wizard"
repo="$wizard_root/etc/ooonana/sources.d/cloud.repo"
mkdir -p "$(dirname "$repo")"
mirror=https://example.test/installer
printf 'OOONANA_REPO_NAME="cloud"\nOOONANA_REPO_URI="%s"\nOOONANA_REPO_KEY="/etc/qa.pub"\n' "$mirror" > "$repo"
cp "$repo" "$tmp/installer.repo"
# Capture what the native app would receive without starting a real display.
mkdir "$tmp/bin"
cat >"$tmp/bin/python3" <<'EOF'
#!/bin/sh
[ "$1" = -c ] && exit 0
printf '%s\n' "$OOONANA_SETUP_REPO"
EOF
chmod +x "$tmp/bin/python3"
sed "s|^  native_app=.*|  native_app=\"$tmp/bin/python3\"|" "$SETUP" > "$tmp/gui-setup"
gui_repo="$(PATH="$tmp/bin:$PATH" DISPLAY=:fixture OOONANA_ROOT="$wizard_root" sh "$tmp/gui-setup" --first-boot --gui)"
[[ "$gui_repo" = "$mirror" ]] || fail "setup did not pass the installer mirror to GTK"
OOONANA_ROOT="$wizard_root" "$SETUP" --theme dark >/dev/null
OOONANA_ROOT="$wizard_root" "$SETUP" --cloud-repo "$mirror" >/dev/null
cmp "$tmp/installer.repo" "$repo" || fail "setup replaced installer repository settings"

# GTK applies the form and marks it complete in two separate calls.
OOONANA_ROOT="$wizard_root" "$SETUP" --cloud-repo https://example.test/selected >/dev/null
assert_contains "$(<"$repo")" 'OOONANA_REPO_URI="https://example.test/selected"'
cp "$repo" "$tmp/selected.repo"
[[ ! -f "$wizard_root/var/lib/ooonana/setup.done" ]] || fail "setup marked complete too early"
OOONANA_ROOT="$wizard_root" "$SETUP" --done >/dev/null
cmp "$tmp/selected.repo" "$repo" || fail "completion reset the selected repository"
assert_contains "$(OOONANA_ROOT="$wizard_root" "$SETUP" --first-boot --gui)" "already complete"

OOONANA_ROOT="$tmp/empty" "$SETUP" --done >/dev/null
[[ -s "$tmp/empty/var/lib/ooonana/setup.done" ]] || fail "missing completion marker"
[[ ! -e "$tmp/empty/etc/ooonana/sources.d/cloud.repo" ]] || fail "--done created a repository"

printf 'ok ooonana-setup\n'
