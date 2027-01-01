#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CLI="$ROOT/packages/ooonana/usr/bin/ooonana"
REPO="$ROOT/packages/ooonana/usr/lib/ooonana/repo"
LOGO="$ROOT/docs/logo.txt"
CLI_SRC="$(<"$CLI")"

fail() {
  printf 'FAIL: %s\n' "$*" >&2
  exit 1
}

assert_contains() {
  local haystack="$1"
  local needle="$2"
  [[ "$haystack" == *"$needle"* ]] || fail "missing: $needle"
}

assert_not_contains() {
  local haystack="$1"
  local needle="$2"
  [[ "$haystack" != *"$needle"* ]] || fail "unexpected: $needle"
}

tty_package_command() {
  timeout 45 python3 - "$@" <<'PY'
import errno
import fcntl
import os
import pty
import struct
import subprocess
import sys
import termios

master, slave = pty.openpty()
width = int(sys.argv[1])
fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", 24, width, 0, 0))
answer = os.environ.get("OOONANA_TEST_ANSWER")
prompt = b"Continue? [y/N]"
recent = b""
with subprocess.Popen(sys.argv[2:], stdin=slave if answer is not None else subprocess.DEVNULL,
                      stdout=slave, stderr=slave,
                      env=dict(os.environ, TERM="xterm-256color", PYTHONIOENCODING="utf-8")) as cli:
    os.close(slave)
    try:
        while True:
            try:
                data = os.read(master, 8192)
            except OSError as exc:
                if exc.errno != errno.EIO:
                    raise
                break
            if not data:
                break
            sys.stdout.buffer.write(data)
            if answer is not None:
                recent += data
                if prompt in recent:
                    os.write(master, (answer + "\n").encode())
                    answer = None
                recent = recent[-len(prompt):]
    finally:
        os.close(master)
    sys.exit(cli.wait())
PY
}

cached_repo() {
  local path="$1"
  if [[ -f "$path/CURRENT" ]]; then
    printf '%s/generations/%s\n' "$path" "$(<"$path/CURRENT")"
  else
    printf '%s\n' "$path"
  fi
}

assert_not_contains "$CLI_SRC" "<("
assert_not_contains "$CLI_SRC" "[["
assert_not_contains "$CLI_SRC" "local -a"
assert_not_contains "$CLI_SRC" "mapfile"
assert_not_contains "$CLI_SRC" "packages=("
assert_not_contains "$CLI_SRC" "pipefail"

tmp="$(mktemp -d)"
server_pid=""
cleanup() {
  if [[ -n "$server_pid" ]]; then
    kill "$server_pid" 2>/dev/null || true
  fi
  rm -rf "$tmp"
}
trap cleanup EXIT

export OOONANA_REPO_DIR="$REPO"
export OOONANA_STATE_DIR="$tmp/state"
export OOONANA_CACHE_DIR="$tmp/cache"
export OOONANA_ROOT="$tmp/root"

mkdir -p "$tmp/probes"
cat >"$tmp/probes/gdbus" <<'EOF'
#!/bin/sh
printf '%s\n' "$2" >>"$OOONANA_STATE_DIR.probes"
[ "$2" = --system ]
EOF
chmod +x "$tmp/probes/gdbus"
offline="$(PATH="$tmp/probes:$PATH" "$CLI" doctor)"
assert_contains "$offline" "Offline root"
[[ ! -e "$tmp/state.probes" ]] || fail "doctor queried the host for an offline root"
console="$(PATH="$tmp/probes:$PATH" OOONANA_ROOT=/ DISPLAY= DBUS_SESSION_BUS_ADDRESS= "$CLI" doctor)"
assert_contains "$console" "system bus: ready"
assert_contains "$console" "session bus: no address in this shell"
assert_not_contains "$console" "systemd: missing"
[[ "$(<"$tmp/state.probes")" == --system ]] || fail "doctor tried to activate a session bus"
desktop="$(PATH="$tmp/probes:$PATH" OOONANA_ROOT=/ DBUS_SESSION_BUS_ADDRESS=unix:path=/missing "$CLI" doctor)"
assert_contains "$desktop" "session bus: unreachable"

help="$("$CLI" help)"
assert_contains "$help" "$("$CLI" version)"
assert_contains "$help" "Usage: ooonana [options] command"
assert_contains "$help" "Most used commands:"
assert_contains "$help" "  list - list packages based on names or installed state"
assert_contains "$help" "  search - search package names and descriptions"
assert_contains "$help" "  show - show package details"
assert_contains "$help" "  install - install packages"
assert_contains "$help" "  reinstall - reinstall packages"
assert_contains "$help" "  remove - remove packages"
assert_contains "$help" "  purge - remove packages and Ooonana config"
assert_contains "$help" "  update - update list of available packages"
assert_contains "$help" "  upgrade - upgrade installed packages"
assert_contains "$help" "  fix - repair missing or damaged package files"
assert_contains "$help" "  verify - verify installed package files"
assert_contains "$help" "  repo - manage Ooonana package sources and indexes"
assert_contains "$help" "  setup - run first-boot setup"
assert_contains "$help" "  me - show Ooonana logo"
assert_contains "$help" "  wsl - check WSL helper distro"
assert_contains "$help" "  ai - open Ooonana AI commands"
assert_contains "$help" "get/install/add install packages"
assert_contains "$help" "usage/help show this text"
assert_contains "$help" "See 'ooonana help packages'"

sh_help="$(sh "$CLI" help)"
assert_contains "$sh_help" "Usage: ooonana [options] command"
assert_contains "$sh_help" "  me - show Ooonana logo"

packages_help="$("$CLI" help packages)"
assert_contains "$packages_help" "Package flow:"
assert_contains "$packages_help" "1. ooonana update"
assert_contains "$packages_help" "2. ooonana search QUERY"
assert_contains "$packages_help" "3. ooonana get PACKAGE"
assert_contains "$packages_help" "Fix/removal:"
assert_contains "$packages_help" "ooonana check"
assert_contains "$packages_help" "ooonana repo doctor"

get_help="$("$CLI" help get)"
assert_contains "$get_help" "Install package:"
assert_contains "$get_help" "ooonana get nano"
assert_contains "$get_help" "Only Ooonana repos"

ai_help="$("$CLI" help ai)"
assert_contains "$ai_help" "AI flow:"
assert_contains "$ai_help" "ooonana-ai-app"

ui_help="$("$CLI" help ui)"
assert_contains "$ui_help" "Full i3 UI:"
assert_contains "$ui_help" "Mod+Shift+A"
assert_contains "$ui_help" "Mod+Shift+W"
assert_contains "$ui_help" "ooonana-installer-gui"
assert_contains "$ui_help" "ooonana-settings"
assert_contains "$ui_help" "ooonana-browser"
assert_contains "$ui_help" "ooonana-wallpaper"
assert_contains "$ui_help" "ooonana-screenshot"
assert_contains "$ui_help" "ooonana-editor"
assert_contains "$ui_help" "ooonana-music"
assert_contains "$ui_help" "ooonana-processes"
assert_contains "$ui_help" "ooonana-process-kill"
assert_contains "$ui_help" "ooonana-ranger"
assert_contains "$ui_help" "ooonana-brightness"
assert_contains "$ui_help" "custom partitions"
assert_contains "$ui_help" "OOONANA_THEME=light"

repo_help="$("$CLI" help repo)"
assert_contains "$repo_help" "Repo commands:"
assert_contains "$repo_help" "ooonana repo add NAME URI [PUBKEY]"
assert_contains "$repo_help" "ooonana repo remove NAME"
assert_contains "$repo_help" "ooonana repo doctor"
assert_contains "$repo_help" "OOONANA_REPO_URI="
assert_contains "$repo_help" "OOONANA_REPO_KEY="
assert_contains "$repo_help" "Signed repos:"
assert_contains "$repo_help" "OOONANA_REQUIRE_SIGNED_REPOS=1"
assert_contains "$repo_help" "release tarball"
assert_contains "$repo_help" "OOONANA_REPO_TOKEN"

[[ -f "$LOGO" ]] || fail "missing docs/logo.txt"
logo="$(<"$LOGO")"
assert_contains "$logo" "Ooonana OS"
assert_contains "$logo" "__________________"
assert_contains "$logo" "\\______/"

me="$("$CLI" me)"
assert_contains "$me" "Ooonana OS"
assert_contains "$me" "__________________"
assert_contains "$me" "\\______/"

sh_me="$(sh "$CLI" me)"
assert_contains "$sh_me" "Ooonana OS"

wsl_status="$("$CLI" wsl status)"
assert_contains "$wsl_status" "wsl:"
assert_contains "$wsl_status" "qemu:"
assert_contains "$wsl_status" "build_dir:"

sh_wsl="$(sh "$CLI" wsl doctor)"
assert_contains "$sh_wsl" "wsl:"

bad_wsl="$("$CLI" wsl nope 2>&1 || true)"
assert_contains "$bad_wsl" "usage: ooonana wsl [doctor|status]"

list="$("$CLI" list)"
assert_contains "$list" "base"
assert_contains "$list" "gui"
assert_contains "$list" "ai"
assert_contains "$list" "hacker-tools"
assert_contains "$list" "available"

sh_list="$(sh "$CLI" list)"
assert_contains "$sh_list" "base"
assert_contains "$sh_list" "gui"
assert_contains "$sh_list" "available"

update="$("$CLI" update)"
assert_contains "$update" "ooonana repo: synced"
assert_contains "$update" "source(s)"
[[ -f "$OOONANA_CACHE_DIR/index.tsv" ]] || fail "missing synced index"
[[ -f "$OOONANA_CACHE_DIR/sources.tsv" ]] || fail "missing synced sources"

clean_dry="$("$CLI" clean --dry-run)"
assert_contains "$clean_dry" "would clean ooonana cache"
clean_run="$("$CLI" clean)"
assert_contains "$clean_run" "ooonana cache cleaned"
[[ ! -e "$OOONANA_CACHE_DIR/index.tsv" ]] || fail "clean left index"
[[ ! -e "$OOONANA_CACHE_DIR/sources.tsv" ]] || fail "clean left sources"

mkdir -p "$tmp/no-rename-bin"
cat > "$tmp/no-rename-bin/mv" <<'EOF'
#!/bin/sh
exit 38
EOF
chmod +x "$tmp/no-rename-bin/mv"
no_rename_update="$(
  PATH="$tmp/no-rename-bin:$PATH" \
    OOONANA_CACHE_DIR="$tmp/no-rename-cache" \
    "$CLI" update
)"
assert_contains "$no_rename_update" "ooonana repo: synced"
[[ -f "$tmp/no-rename-cache/index.tsv" ]] || fail "rename fallback missing index"
[[ -f "$tmp/no-rename-cache/sources.tsv" ]] || fail "rename fallback missing sources"

sources="$("$CLI" sources)"
assert_contains "$sources" "builtin"
assert_contains "$sources" "$REPO"

search="$("$CLI" search graphical)"
assert_contains "$search" "gui"
assert_contains "$search" "graphical"
orange="$(printf '\033[38;5;214m')"
assert_contains "$(tty_package_command 80 "$CLI" search gui)" "$orange"
assert_not_contains "$(NO_COLOR=1 tty_package_command 80 "$CLI" search gui)" "$orange"
assert_not_contains "$search" "$orange"

show="$("$CLI" show gui)"
assert_contains "$show" "id: gui"
assert_contains "$show" "source: builtin"

show_ai="$("$CLI" show ai)"
assert_contains "$show_ai" "offline Intel OpenVINO"
assert_contains "$show_ai" "nvidia-nim gemini openvino"

dry_run="$("$CLI" get gui --dry-run)"
assert_contains "$dry_run" "would install gui"
assert_not_contains "$("$CLI" list --installed)" "gui"

install_alias="$("$CLI" install gui --dry-run)"
assert_contains "$install_alias" "would install gui"
add_alias="$("$CLI" add gui --dry-run)"
assert_contains "$add_alias" "would install gui"

declined="$(OOONANA_TEST_ANSWER=n tty_package_command 80 "$CLI" get ai || true)"
assert_contains "$declined" "Continue? [y/N]"
assert_contains "$declined" "Cancelled."
[[ ! -e "$OOONANA_STATE_DIR/installed/ai.pkg" ]] || fail "declined install changed package state"
install="$(OOONANA_TEST_ANSWER=y tty_package_command 80 "$CLI" get ai)"
assert_contains "$install" "Continue? [y/N]"
assert_contains "$install" "Applying 100%"
assert_contains "$install" "$(printf '\033[24;1H')"
assert_contains "$install" "$(printf '\033[r')"
assert_contains "$install" "installed ai"
assert_contains "$("$CLI" list --installed)" "ai"
[[ -f "$OOONANA_STATE_DIR/installed/ai.pkg" ]] || fail "missing installed marker"

repeat="$("$CLI" get ai)"
assert_contains "$repeat" "already installed ai"

declined="$(OOONANA_TEST_ANSWER= tty_package_command 80 "$CLI" remove ai || true)"
assert_contains "$declined" "Cancelled."
[[ -f "$OOONANA_STATE_DIR/installed/ai.pkg" ]] || fail "default No removed an installed package"
remove="$(OOONANA_TEST_ANSWER=n tty_package_command 80 "$CLI" remove ai ai --yes)"
assert_not_contains "$remove" "Continue? [y/N]"
assert_contains "$remove" "Applying 100%"
assert_contains "$remove" "removed ai"
assert_not_contains "$("$CLI" list --installed)" "ai"

OOONANA_REPO_DIR="$REPO" "$CLI" get ai >/dev/null
check_ai="$(OOONANA_REPO_DIR="$REPO" "$CLI" check ai)"
assert_contains "$check_ai" "check ok ai"
uninstall_ai="$(OOONANA_REPO_DIR="$REPO" "$CLI" uninstall ai)"
assert_contains "$uninstall_ai" "removed ai"
check_all_empty="$(OOONANA_REPO_DIR="$REPO" "$CLI" check)"
assert_contains "$check_all_empty" "check ok: no packages installed"

purge_root="$tmp/purge-root"
mkdir -p "$purge_root/etc/ooonana/packages/ai" "$purge_root/var/lib/ooonana/packages/config/ai"
OOONANA_ROOT="$purge_root" "$CLI" get ai >/dev/null
purge_dry="$(OOONANA_ROOT="$purge_root" "$CLI" purge ai --dry-run)"
assert_contains "$purge_dry" "would purge ai"
assert_contains "$purge_dry" "would purge config ai"
purge_run="$(OOONANA_ROOT="$purge_root" "$CLI" purge ai)"
assert_contains "$purge_run" "purged config ai"
assert_contains "$purge_run" "purged ai"
[[ ! -e "$purge_root/etc/ooonana/packages/ai" ]] || fail "purge left etc config"
[[ ! -e "$purge_root/var/lib/ooonana/packages/config/ai" ]] || fail "purge left state config"

missing="$("$CLI" get missing-package 2>&1 || true)"
assert_contains "$missing" "unknown package: missing-package"

sources_dir="$tmp/sources.d"
extra_repo="$tmp/extra-repo"
mkdir -p "$sources_dir" "$extra_repo"
cat > "$extra_repo/editor.pkg" <<'EOF'
OOONANA_PKG_ID="editor"
OOONANA_PKG_VERSION="1.2.0"
OOONANA_PKG_KIND="tool"
OOONANA_PKG_SUMMARY="Tiny text editor"
OOONANA_PKG_DEPS=""
OOONANA_PKG_COMPONENTS="edit"
OOONANA_PKG_NOTES="Local test repo package"
EOF
cat > "$sources_dir/extra.repo" <<EOF
OOONANA_REPO_NAME="extra"
OOONANA_REPO_URI="$extra_repo"
EOF
cat > "$sources_dir/extra-duplicate.repo" <<EOF
OOONANA_REPO_NAME="extra"
OOONANA_REPO_URI="$extra_repo"
EOF

multi_update="$(OOONANA_SOURCES_DIR="$sources_dir" "$CLI" update)"
assert_contains "$multi_update" "from 2 source(s)"
assert_contains "$(<"$OOONANA_CACHE_DIR/index.tsv")" "extra"
assert_contains "$(<"$OOONANA_CACHE_DIR/index.tsv")" "editor"

multi_sources="$(OOONANA_SOURCES_DIR="$sources_dir" "$CLI" sources)"
assert_contains "$multi_sources" "extra"
assert_contains "$multi_sources" "$extra_repo"
[[ "$(printf '%s\n' "$multi_sources" | grep -c "^extra[[:space:]]")" -eq 1 ]] ||
  fail "sources did not deduplicate identical repo entries"

repo_doctor="$(OOONANA_SOURCES_DIR="$sources_dir" "$CLI" repo doctor)"
assert_contains "$repo_doctor" "builtin: ok"
assert_contains "$repo_doctor" "extra: ok"
assert_contains "$repo_doctor" "OOONANA_REPO_DOCTOR_OK"

empty_builtin="$tmp/empty-builtin"
mkdir -p "$empty_builtin"
cloud_only_doctor="$(OOONANA_REPO_DIR="$empty_builtin" \
  OOONANA_SOURCES_DIR="$sources_dir" \
  "$CLI" repo doctor)"
assert_contains "$cloud_only_doctor" "builtin: ok empty"
assert_contains "$cloud_only_doctor" "OOONANA_REPO_DOCTOR_OK"

repo_add_dir="$tmp/repo-add-sources"
repo_add_out="$(OOONANA_SOURCES_DIR="$repo_add_dir" "$CLI" repo add lab "$extra_repo")"
assert_contains "$repo_add_out" "repo added lab"
assert_contains "$(<"$repo_add_dir/lab.repo")" 'OOONANA_REPO_NAME="lab"'
assert_contains "$(<"$repo_add_dir/lab.repo")" "OOONANA_REPO_URI=\"$extra_repo\""
repo_remove_out="$(OOONANA_SOURCES_DIR="$repo_add_dir" "$CLI" repo remove lab)"
assert_contains "$repo_remove_out" "repo removed lab"
[[ ! -e "$repo_add_dir/lab.repo" ]] || fail "repo remove left source file"

if command -v openssl >/dev/null 2>&1; then
  sign_repo="$tmp/sign-repo"
  sign_root="$tmp/sign-root"
  sign_state="$tmp/sign-state"
  sign_cache="$tmp/sign-cache"
  sign_sources="$tmp/sign-sources"
  mkdir -p "$sign_repo" "$sign_root" "$sign_sources"
  openssl genrsa -out "$tmp/repo.key" 2048 >/dev/null 2>&1
  openssl rsa -in "$tmp/repo.key" -pubout -out "$tmp/repo.pub" >/dev/null 2>&1
  cat > "$sign_repo/signed.pkg" <<'EOF'
OOONANA_PKG_ID="signed"
OOONANA_PKG_VERSION="1.0.0"
OOONANA_PKG_KIND="tool"
OOONANA_PKG_SUMMARY="Signed repo package"
OOONANA_PKG_DEPS=""
EOF
  signed_index="$("$CLI" repo index --sign-key "$tmp/repo.key" "$sign_repo")"
  assert_contains "$signed_index" "signed repo:"
  [[ -f "$sign_repo/SHA256SUMS.sig" ]] || fail "missing repo signature"
  signed_update="$(OOONANA_REPO_DIR="$sign_repo" \
    OOONANA_REPO_VERIFY_KEY="$tmp/repo.pub" \
    OOONANA_STATE_DIR="$sign_state" \
    OOONANA_CACHE_DIR="$sign_cache" \
    "$CLI" update)"
  assert_contains "$signed_update" "synced 1 package(s)"
  signed_install="$(OOONANA_REPO_DIR="$sign_repo" \
    OOONANA_REPO_VERIFY_KEY="$tmp/repo.pub" \
    OOONANA_STATE_DIR="$sign_state" \
    OOONANA_CACHE_DIR="$sign_cache" \
    OOONANA_ROOT="$sign_root" \
    "$CLI" get signed)"
  assert_contains "$signed_install" "installed signed"
  cat > "$sign_sources/signed.repo" <<EOF
OOONANA_REPO_NAME="signed"
OOONANA_REPO_URI="$sign_repo"
OOONANA_REPO_KEY="$tmp/repo.pub"
EOF
  signed_source_update="$(OOONANA_SOURCES_DIR="$sign_sources" \
    OOONANA_STATE_DIR="$tmp/sign-source-state" \
    OOONANA_CACHE_DIR="$tmp/sign-source-cache" \
    "$CLI" update)"
  assert_contains "$signed_source_update" "from 2 source(s)"
  printf '# tamper\n' >> "$sign_repo/SHA256SUMS"
  signed_bad="$(OOONANA_REPO_DIR="$sign_repo" \
    OOONANA_REPO_VERIFY_KEY="$tmp/repo.pub" \
    OOONANA_STATE_DIR="$tmp/sign-bad-state" \
    OOONANA_CACHE_DIR="$tmp/sign-bad-cache" \
    "$CLI" update 2>&1 || true)"
  assert_contains "$signed_bad" "repo signature mismatch"
  unsigned_required="$(OOONANA_REPO_DIR="$extra_repo" \
    OOONANA_REQUIRE_SIGNED_REPOS=1 \
    OOONANA_STATE_DIR="$tmp/unsigned-state" \
    OOONANA_CACHE_DIR="$tmp/unsigned-cache" \
    "$CLI" update 2>&1 || true)"
  assert_contains "$unsigned_required" "repo signature missing"
fi

bad_repo_sources="$tmp/bad-repo-sources"
mkdir -p "$bad_repo_sources"
cat > "$bad_repo_sources/bad.repo" <<'EOF'
OOONANA_REPO_NAME="bad"
OOONANA_REPO_URI="/missing/ooonana/repo"
EOF
bad_repo_doctor="$(OOONANA_SOURCES_DIR="$bad_repo_sources" "$CLI" repo doctor 2>&1 || true)"
assert_contains "$bad_repo_doctor" "bad: missing"

multi_search="$(OOONANA_SOURCES_DIR="$sources_dir" "$CLI" search tiny)"
assert_contains "$multi_search" "editor"
assert_contains "$multi_search" "Tiny text editor"

multi_show="$(OOONANA_SOURCES_DIR="$sources_dir" "$CLI" show editor)"
assert_contains "$multi_show" "id: editor"
assert_contains "$multi_show" "source: extra"

multi_install="$(OOONANA_SOURCES_DIR="$sources_dir" "$CLI" install editor --dry-run)"
assert_contains "$multi_install" "would install editor 1.2.0"

stale_builtin="$tmp/stale-builtin"
fresh_cloud="$tmp/fresh-cloud"
fresh_sources="$tmp/fresh-sources"
fresh_state="$tmp/fresh-state"
fresh_cache="$tmp/fresh-cache"
mkdir -p "$stale_builtin" "$fresh_cloud" "$fresh_sources" "$fresh_state/installed" "$fresh_cache"
cat > "$stale_builtin/alacritty.pkg" <<'EOF'
OOONANA_PKG_ID="alacritty"
OOONANA_PKG_VERSION="0.1.0"
OOONANA_PKG_KIND="apk"
OOONANA_PKG_SUMMARY="Stale builtin terminal"
OOONANA_PKG_DEPS=""
EOF
sha256sum "$stale_builtin/alacritty.pkg" | sed 's/alacritty.pkg/other.pkg/' > "$stale_builtin/SHA256SUMS"
cat > "$fresh_cloud/alacritty.pkg" <<'EOF'
OOONANA_PKG_ID="alacritty"
OOONANA_PKG_VERSION="0.2.0"
OOONANA_PKG_KIND="apk"
OOONANA_PKG_SUMMARY="Fresh cloud terminal"
OOONANA_PKG_DEPS=""
EOF
"$CLI" repo index "$fresh_cloud" >/dev/null
cat > "$fresh_sources/cloud.repo" <<EOF
OOONANA_REPO_NAME="cloud"
OOONANA_REPO_URI="$fresh_cloud"
EOF
cat > "$fresh_state/installed/alacritty.pkg" <<'EOF'
OOONANA_PKG_ID="alacritty"
OOONANA_PKG_VERSION="0.1.0"
OOONANA_PKG_KIND="apk"
OOONANA_PKG_SUMMARY="Installed terminal"
OOONANA_PKG_DEPS=""
EOF
fresh_upgrade="$(OOONANA_REPO_DIR="$stale_builtin" \
  OOONANA_SOURCES_DIR="$fresh_sources" \
  OOONANA_STATE_DIR="$fresh_state" \
  OOONANA_CACHE_DIR="$fresh_cache" \
  "$CLI" upgrade alacritty --dry-run 2>&1 || true)"
assert_not_contains "$fresh_upgrade" "missing checksum: alacritty.pkg"
assert_contains "$fresh_upgrade" "would upgrade alacritty 0.1.0 -> 0.2.0"

metadata_repo="$tmp/metadata-only-local"
metadata_root="$tmp/metadata-only-root"
metadata_state="$tmp/metadata-only-state"
metadata_cache="$tmp/metadata-only-cache"
metadata_sources="$tmp/metadata-only-sources"
mkdir -p "$metadata_repo/archives" "$metadata_root" "$metadata_sources"
cat > "$metadata_repo/local.pkg" <<'EOF'
OOONANA_PKG_ID="local"
OOONANA_PKG_VERSION="1.0"
OOONANA_PKG_KIND="archive"
OOONANA_PKG_SUMMARY="Local metadata-only update fixture"
OOONANA_PKG_DEPS=""
OOONANA_PKG_ARCHIVE="archives/local-1.0.tar.gz"
EOF
printf 'payload\n' > "$metadata_repo/archives/local-1.0.tar.gz"
"$CLI" repo index "$metadata_repo" >/dev/null
printf 'tampered\n' >> "$metadata_repo/archives/local-1.0.tar.gz"
metadata_update="$(OOONANA_ROOT="$metadata_root" \
  OOONANA_REPO_DIR="$metadata_repo" \
  OOONANA_SOURCES_DIR="$metadata_sources" \
  OOONANA_STATE_DIR="$metadata_state" \
  OOONANA_CACHE_DIR="$metadata_cache" \
  "$CLI" update)"
assert_contains "$metadata_update" "metadata-only"
metadata_install="$(OOONANA_ROOT="$metadata_root" \
  OOONANA_REPO_DIR="$metadata_repo" \
  OOONANA_SOURCES_DIR="$metadata_sources" \
  OOONANA_STATE_DIR="$metadata_state" \
  OOONANA_CACHE_DIR="$metadata_cache" \
  "$CLI" install local 2>&1 || true)"
assert_contains "$metadata_install" "sha256 mismatch: archives/local-1.0.tar.gz"

http_root="$tmp/http-root"
http_repo="$http_root/repo"
http_payload="$tmp/http-payload"
http_sources="$tmp/http-sources"
http_state="$tmp/http-state"
http_cache="$tmp/http-cache"
http_install_root="$tmp/http-install-root"
mkdir -p "$http_repo/archives" "$http_payload/usr/bin" "$http_sources" "$http_install_root"
cat > "$http_payload/usr/bin/nano" <<'EOF'
#!/bin/sh
echo fake nano
EOF
chmod +x "$http_payload/usr/bin/nano"
tar -C "$http_payload" -czf "$http_repo/archives/nano-1.0-r0.tar.gz" .
http_archive_sha="$(sha256sum "$http_repo/archives/nano-1.0-r0.tar.gz" | awk '{print $1}')"
cat > "$http_repo/nano.pkg" <<EOF
OOONANA_PKG_ID="nano"
OOONANA_PKG_VERSION="1.0-r0"
OOONANA_PKG_KIND="apk"
OOONANA_PKG_SUMMARY="Remote nano package"
OOONANA_PKG_DEPS=""
OOONANA_PKG_ARCHIVE="archives/nano-1.0-r0.tar.gz"
OOONANA_PKG_SHA256="$http_archive_sha"
EOF
cat > "$http_repo/current.pkg" <<'EOF'
OOONANA_PKG_ID="current"
OOONANA_PKG_VERSION="1.0-r0"
OOONANA_PKG_KIND="apk"
OOONANA_PKG_SUMMARY="Already current remote package"
OOONANA_PKG_DEPS=""
EOF
"$CLI" repo index "$http_repo" >/dev/null
rm -f "$http_repo/current.pkg"
http_port="$(python3 - <<'PY'
import socket
s = socket.socket()
s.bind(("127.0.0.1", 0))
print(s.getsockname()[1])
s.close()
PY
)"
python3 - "$http_port" "$http_root" > "$tmp/http.log" 2>&1 <<'PY' &
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import sys
import time

class Handler(SimpleHTTPRequestHandler):
    def copyfile(self, source, outputfile):
        if not self.path.endswith("/archives/nano-2.0-r0.tar.gz"):
            return super().copyfile(source, outputfile)
        while chunk := source.read(32 * 1024):
            outputfile.write(chunk)
            outputfile.flush()
            time.sleep(0.35)

with ThreadingHTTPServer(("127.0.0.1", int(sys.argv[1])), partial(Handler, directory=sys.argv[2])) as server:
    server.serve_forever()
PY
server_pid="$!"
sleep 1
cat > "$http_sources/cloud.repo" <<EOF
OOONANA_REPO_NAME="cloud"
OOONANA_REPO_URI="http://127.0.0.1:$http_port/repo"
EOF

current_state="$tmp/current-state"
current_cache="$tmp/current-cache"
mkdir -p "$current_state/installed" "$current_cache"
cat > "$current_state/installed/current.pkg" <<'EOF'
OOONANA_PKG_ID="current"
OOONANA_PKG_VERSION="1.0-r0"
OOONANA_PKG_KIND="apk"
OOONANA_PKG_SUMMARY="Installed current package"
OOONANA_PKG_DEPS=""
EOF
OOONANA_SOURCES_DIR="$http_sources" \
  OOONANA_STATE_DIR="$current_state" \
  OOONANA_CACHE_DIR="$current_cache" \
  "$CLI" update >/dev/null
current_upgrade="$(OOONANA_SOURCES_DIR="$http_sources" \
  OOONANA_STATE_DIR="$current_state" \
  OOONANA_CACHE_DIR="$current_cache" \
  "$CLI" upgrade --dry-run 2>&1 || true)"
assert_contains "$current_upgrade" "no upgrades"
assert_not_contains "$current_upgrade" "download failed"
assert_not_contains "$current_upgrade" "Checking"
[[ ! -e "$current_cache/repos/cloud/current.pkg" ]] || fail "upgrade scan downloaded current.pkg metadata"
cp "$REPO/ai.pkg" "$current_state/installed/ai.pkg"
current_upgrade_tty="$(OOONANA_SOURCES_DIR="$http_sources" \
  OOONANA_STATE_DIR="$current_state" \
  OOONANA_CACHE_DIR="$current_cache" \
  tty_package_command 80 "$CLI" upgrade)"
assert_contains "$current_upgrade_tty" "$orange"
assert_contains "$current_upgrade_tty" "Checking 0%  0/2"
assert_contains "$current_upgrade_tty" "Checking 50%  1/2"
assert_contains "$current_upgrade_tty" "Checking 100%  2/2"
assert_contains "${current_upgrade_tty%%no upgrades*}" "$(printf '\033[r')"
assert_contains "$current_upgrade_tty" "no upgrades"
assert_not_contains "$current_upgrade_tty" "Applying"
current_upgrade_compact="$(OOONANA_SOURCES_DIR="$http_sources" \
  OOONANA_STATE_DIR="$current_state" \
  OOONANA_CACHE_DIR="$current_cache" \
  NO_COLOR=1 LC_ALL=C tty_package_command 18 "$CLI" upgrade)"
assert_contains "$current_upgrade_compact" "Checking 100%  #"
assert_not_contains "$current_upgrade_compact" "$orange"
cat > "$http_repo/current.pkg" <<'EOF'
OOONANA_PKG_ID="current"
OOONANA_PKG_VERSION="1.0-r0"
OOONANA_PKG_KIND="apk"
OOONANA_PKG_SUMMARY="Already current remote package"
OOONANA_PKG_DEPS=""
EOF

http_update="$(OOONANA_SOURCES_DIR="$http_sources" \
  OOONANA_STATE_DIR="$http_state" \
  OOONANA_CACHE_DIR="$http_cache" \
  "$CLI" update 2>&1)"
assert_contains "$http_update" "from 2 source(s)"
assert_contains "$http_update" "metadata-only"
assert_contains "$http_update" "No newer versions found for installed packages."
assert_not_contains "$http_update" $'\r'
[[ -f "$(cached_repo "$http_cache/repos/cloud")/index.tsv" ]] || fail "missing remote cached index"
[[ -f "$(cached_repo "$http_cache/repos/cloud")/SHA256SUMS" ]] || fail "missing remote cached checksums"
[[ ! -f "$(cached_repo "$http_cache/repos/cloud")/archives/nano-1.0-r0.tar.gz" ]] || fail "update must not download archives"
assert_contains "$(<"$http_cache/index.tsv")" "cloud"
assert_contains "$(<"$http_cache/index.tsv")" "nano"
http_search="$(OOONANA_SOURCES_DIR="$http_sources" \
  OOONANA_STATE_DIR="$http_state" \
  OOONANA_CACHE_DIR="$http_cache" \
  "$CLI" search nano)"
assert_contains "$http_search" "nano"
[[ ! -f "$(cached_repo "$http_cache/repos/cloud")/nano.pkg" ]] || fail "search must use cached index, not download remote pkg metadata"

python_fallback_bin="$tmp/python-fallback-bin"
python_fallback_sources="$tmp/python-fallback-sources"
python_fallback_state="$tmp/python-fallback-state"
python_fallback_cache="$tmp/python-fallback-cache"
python_fallback_log="$tmp/python-fallback.log"
mkdir -p "$python_fallback_bin" "$python_fallback_sources"
for cmd in awk bash cat chmod cp cut dirname grep mkdir mktemp mv rm sed sha256sum sort tar tr; do
  ln -sf "$(command -v "$cmd")" "$python_fallback_bin/$cmd"
done
cat > "$python_fallback_bin/wget" <<'EOF'
#!/bin/sh
echo "wget: can't execute 'ssl_client': No such file or directory" >&2
exit 1
EOF
cat > "$python_fallback_bin/python3" <<'EOF'
#!/bin/sh
set -eu
[ "$1" = "-" ] || exit 2
url="$2"
out="$3"
: "${OOONANA_PY_FALLBACK_REPO:?}"
: "${OOONANA_PY_FALLBACK_LOG:?}"
rel="${url#*/repo/}"
case "$rel" in
  index.tsv|SHA256SUMS|SHA256SUMS.sig|nano.pkg|archives/nano-1.0-r0.tar.gz)
    printf '%s\n' "$rel" >> "$OOONANA_PY_FALLBACK_LOG"
    cp "$OOONANA_PY_FALLBACK_REPO/$rel" "$out"
    ;;
  *)
    exit 3
    ;;
esac
EOF
chmod +x "$python_fallback_bin/wget" "$python_fallback_bin/python3"
cat > "$python_fallback_sources/cloud.repo" <<EOF
OOONANA_REPO_NAME="cloud"
OOONANA_REPO_URI="http://127.0.0.1:$http_port/repo"
EOF

python_fallback_update="$(PATH="$python_fallback_bin" \
  OOONANA_PY_FALLBACK_REPO="$http_repo" \
  OOONANA_PY_FALLBACK_LOG="$python_fallback_log" \
  OOONANA_SOURCES_DIR="$python_fallback_sources" \
  OOONANA_STATE_DIR="$python_fallback_state" \
  OOONANA_CACHE_DIR="$python_fallback_cache" \
  "$CLI" update 2>&1 || true)"
assert_contains "$python_fallback_update" "from 2 source(s)"
assert_contains "$(<"$python_fallback_log")" "index.tsv"
assert_contains "$(<"$python_fallback_log")" "SHA256SUMS"
[[ -f "$(cached_repo "$python_fallback_cache/repos/cloud")/index.tsv" ]] || fail "missing python fallback cached index"

offline_bin="$tmp/offline-bin"
offline_sources="$tmp/offline-sources"
offline_state="$tmp/offline-state"
offline_cache="$tmp/offline-cache"
mkdir -p "$offline_bin" "$offline_sources"
for cmd in awk cat chmod cp cut dirname grep mkdir mktemp mv rm sed sha256sum sort tar tr wc; do
  ln -sf "$(command -v "$cmd")" "$offline_bin/$cmd"
done
cat > "$offline_bin/python3" <<'EOF'
#!/bin/sh
cat >&2 <<'PYERR'
Traceback (most recent call last):
  File "<stdin>", line 1, in <module>
socket.gaierror: [Errno -3] Try again
PYERR
exit 1
EOF
chmod +x "$offline_bin/python3"
cat > "$offline_sources/cloud.repo" <<'EOF'
OOONANA_REPO_NAME="cloud"
OOONANA_REPO_URI="https://offline.invalid/repo"
EOF
offline_update="$(PATH="$offline_bin" \
  OOONANA_SOURCES_DIR="$offline_sources" \
  OOONANA_STATE_DIR="$offline_state" \
  OOONANA_CACHE_DIR="$offline_cache" \
  "$CLI" update 2>&1)"
assert_contains "$offline_update" "source unavailable: cloud"
assert_contains "$offline_update" "synced"
assert_not_contains "$offline_update" "Traceback"
assert_not_contains "$offline_update" "urllib.error"
printf 'previous index\n' >"$offline_cache/index.tsv"
if offline_update="$(PATH="$offline_bin" \
  OOONANA_REPO_DIR="$empty_builtin" \
  OOONANA_SOURCES_DIR="$offline_sources" \
  OOONANA_STATE_DIR="$offline_state" \
  OOONANA_CACHE_DIR="$offline_cache" \
  "$CLI" update 2>&1)"; then
  fail "offline cloud-only update reported success with no metadata"
fi
assert_contains "$offline_update" "no usable package metadata"
[[ "$(<"$offline_cache/index.tsv")" == "previous index" ]] || fail "failed update cleared cached index"

http_dry="$(OOONANA_SOURCES_DIR="$http_sources" \
  OOONANA_STATE_DIR="$http_state" \
  OOONANA_CACHE_DIR="$http_cache" \
  OOONANA_ROOT="$http_install_root" \
  "$CLI" get nano --dry-run)"
assert_contains "$http_dry" "would install nano 1.0-r0"
assert_contains "$http_dry" "would unpack archives/nano-1.0-r0.tar.gz"

http_install="$(OOONANA_SOURCES_DIR="$http_sources" \
  OOONANA_STATE_DIR="$http_state" \
  OOONANA_CACHE_DIR="$http_cache" \
  OOONANA_ROOT="$http_install_root" \
  "$CLI" get nano)"
assert_contains "$http_install" "unpacked archives/nano-1.0-r0.tar.gz"
assert_contains "$http_install" "installed nano"
[[ -x "$http_install_root/usr/bin/nano" ]] || fail "remote package did not install executable"
[[ -f "$(cached_repo "$http_cache/repos/cloud")/nano.pkg" ]] || fail "missing remote cached pkg"
[[ -f "$(cached_repo "$http_cache/repos/cloud")/archives/nano-1.0-r0.tar.gz" ]] || fail "missing remote cached archive"

http_verify="$(OOONANA_SOURCES_DIR="$http_sources" \
  OOONANA_STATE_DIR="$http_state" \
  OOONANA_CACHE_DIR="$http_cache" \
  OOONANA_ROOT="$http_install_root" \
  "$CLI" verify nano)"
assert_contains "$http_verify" "verify ok nano"

release_sources="$tmp/release-sources"
release_state="$tmp/release-state"
release_cache="$tmp/release-cache"
release_root="$tmp/release-root"
mkdir -p "$release_sources" "$release_root"
tar -C "$http_repo" -czf "$http_root/ooonana-package-repo.tar.gz" .
cat > "$release_sources/release.repo" <<EOF
OOONANA_REPO_NAME="release"
OOONANA_REPO_URI="http://127.0.0.1:$http_port/ooonana-package-repo.tar.gz"
EOF

release_update="$(OOONANA_SOURCES_DIR="$release_sources" \
  OOONANA_STATE_DIR="$release_state" \
  OOONANA_CACHE_DIR="$release_cache" \
  "$CLI" update)"
assert_contains "$release_update" "from 2 source(s)"
[[ -f "$(cached_repo "$release_cache/repos/release")/index.tsv" ]] || fail "missing release cached index"
[[ -f "$(cached_repo "$release_cache/repos/release")/SHA256SUMS" ]] || fail "missing release cached checksums"
[[ -f "$(cached_repo "$release_cache/repos/release")/nano.pkg" ]] || fail "missing release cached pkg"
[[ -f "$(cached_repo "$release_cache/repos/release")/archives/nano-1.0-r0.tar.gz" ]] || fail "missing release cached archive"

release_dry="$(OOONANA_SOURCES_DIR="$release_sources" \
  OOONANA_STATE_DIR="$release_state" \
  OOONANA_CACHE_DIR="$release_cache" \
  OOONANA_ROOT="$release_root" \
  "$CLI" get nano --dry-run)"
assert_contains "$release_dry" "would install nano 1.0-r0"
assert_contains "$release_dry" "would unpack archives/nano-1.0-r0.tar.gz"

release_install="$(OOONANA_SOURCES_DIR="$release_sources" \
  OOONANA_STATE_DIR="$release_state" \
  OOONANA_CACHE_DIR="$release_cache" \
  OOONANA_ROOT="$release_root" \
  "$CLI" get nano)"
assert_contains "$release_install" "unpacked archives/nano-1.0-r0.tar.gz"
assert_contains "$release_install" "installed nano"
[[ -x "$release_root/usr/bin/nano" ]] || fail "release tarball package did not install executable"

if command -v openssl >/dev/null 2>&1; then
  signed_release="$tmp/signed-release"
  cp -a "$http_repo" "$signed_release"
  "$CLI" repo index --sign-key "$tmp/repo.key" "$signed_release" >/dev/null
  tar -C "$signed_release" -czf "$http_root/signed-release.tar.gz" .
  cat >"$release_sources/signed.repo" <<EOF
OOONANA_REPO_NAME="signed"
OOONANA_REPO_URI="http://127.0.0.1:$http_port/signed-release.tar.gz"
OOONANA_REPO_KEY="$tmp/repo.pub"
EOF
  signed_release_update="$(OOONANA_SOURCES_DIR="$release_sources" \
    OOONANA_STATE_DIR="$release_state" OOONANA_CACHE_DIR="$release_cache" "$CLI" update)"
  assert_contains "$signed_release_update" "from 3 source(s)"
  signed_release_dir="$(cached_repo "$release_cache/repos/signed")"
  [[ -f "$signed_release_dir/SHA256SUMS.sig" ]] || fail "signed release did not use configured key"
fi

rm -rf "$http_payload"
mkdir -p "$http_payload/usr/bin"
cat > "$http_payload/usr/bin/nano" <<'EOF'
#!/bin/sh
echo fake nano v2
EOF
chmod +x "$http_payload/usr/bin/nano"
python3 - "$http_payload" <<'PY'
from pathlib import Path
from random import Random
import sys

Path(sys.argv[1], "fixture-data").write_bytes(Random(21).randbytes(128 * 1024))
PY
tar -C "$http_payload" -czf "$http_repo/archives/nano-2.0-r0.tar.gz" .
http_archive_sha="$(sha256sum "$http_repo/archives/nano-2.0-r0.tar.gz" | awk '{print $1}')"
cat > "$http_repo/nano.pkg" <<EOF
OOONANA_PKG_ID="nano"
OOONANA_PKG_VERSION="2.0-r0"
OOONANA_PKG_KIND="apk"
OOONANA_PKG_SUMMARY="Remote nano package"
OOONANA_PKG_DEPS=""
OOONANA_PKG_ARCHIVE="archives/nano-2.0-r0.tar.gz"
OOONANA_PKG_SHA256="$http_archive_sha"
EOF
"$CLI" repo index "$http_repo" >/dev/null
http_candidates="$(OOONANA_SOURCES_DIR="$http_sources" \
  OOONANA_STATE_DIR="$http_state" \
  OOONANA_CACHE_DIR="$http_cache" \
  tty_package_command 34 "$CLI" update)"
assert_contains "$http_candidates" "Refreshing cloud"
printf '%s\n' "$http_candidates" | tr '\r' '\n' | grep -Eq 'Refreshing cloud.*KiB/s' || fail "refresh missing transfer speed"
assert_contains "$http_candidates" "Fetched cloud"
assert_contains "$http_candidates" "Checking updates"
assert_contains "$http_candidates" "■□"
assert_not_contains "$http_candidates" "■□□□□□□□□□"
assert_contains "$http_candidates" "nano 1.0-r0 -> 2.0-r0"
assert_contains "$http_candidates" "Newer versions found for 1 installed package(s)"
[[ "$("$http_install_root/usr/bin/nano")" = "fake nano" ]] || fail "update changed installed payload"
http_candidate_repo="$(cached_repo "$http_cache/repos/cloud")"
[[ ! -e "$http_candidate_repo/nano.pkg" ]] || fail "update downloaded candidate metadata"
[[ ! -e "$http_candidate_repo/archives/nano-2.0-r0.tar.gz" ]] || fail "update downloaded candidate archive"
http_upgrade="$(OOONANA_SOURCES_DIR="$http_sources" \
  OOONANA_STATE_DIR="$http_state" \
  OOONANA_CACHE_DIR="$http_cache" \
  OOONANA_ROOT="$http_install_root" \
  tty_package_command 80 "$CLI" upgrade nano)"
assert_contains "$http_upgrade" "Downloading nano"
assert_contains "$http_upgrade" "KiB/s"
[[ "$http_upgrade" =~ ■+□+[[:space:]]+[1-9][0-9]?% ]] || fail "missing measured intermediate download progress"
assert_contains "$http_upgrade" "■■■■■■■■■■  100%"
assert_contains "${http_upgrade%%Downloading nano*}" "nano 1.0-r0 -> 2.0-r0"
assert_contains "$http_upgrade" "upgraded nano 1.0-r0 -> 2.0-r0"
assert_contains "$http_upgrade" "Applying 100%"
assert_contains "$($http_install_root/usr/bin/nano)" "fake nano v2"
[[ -f "$(cached_repo "$http_cache/repos/cloud")/archives/nano-2.0-r0.tar.gz" ]] || fail "remote upgrade did not cache archive"

private_sources="$tmp/private-release-sources"
private_state="$tmp/private-release-state"
private_cache="$tmp/private-release-cache"
fake_bin="$tmp/fake-bin"
fake_curl_log="$tmp/fake-curl.log"
mkdir -p "$private_sources" "$fake_bin"
cat > "$private_sources/private.repo" <<'EOF'
OOONANA_REPO_NAME="private"
OOONANA_REPO_URI="https://github.com/acme/lab/releases/download/packages-latest/ooonana-package-repo.tar.gz"
EOF
cat > "$fake_bin/curl" <<'EOF'
#!/bin/sh
set -eu
out=""
url=""
auth=0
accept_json=0
accept_octet=0
while [ "$#" -gt 0 ]; do
  case "$1" in
    -o) out="$2"; shift 2 ;;
    -H)
      case "$2" in
        "Authorization: Bearer fake-token") auth=1 ;;
        "Accept: application/vnd.github+json") accept_json=1 ;;
        "Accept: application/octet-stream") accept_octet=1 ;;
      esac
      shift 2
      ;;
    -*) shift ;;
    *) url="$1"; shift ;;
  esac
done
: "${OOONANA_FAKE_CURL_LOG:?}"
: "${OOONANA_FAKE_RELEASE_TARBALL:?}"
printf '%s auth=%s json=%s octet=%s out=%s\n' "$url" "$auth" "$accept_json" "$accept_octet" "$out" >> "$OOONANA_FAKE_CURL_LOG"
[ "$auth" -eq 1 ] || exit 22
case "$url" in
  https://api.github.com/repos/acme/lab/releases/tags/packages-latest)
    [ "$accept_json" -eq 1 ] || exit 23
    printf '%s\n' '{"assets":[{"url":"https://api.github.com/repos/acme/lab/releases/assets/42","name":"ooonana-package-repo.tar.gz","uploader":{"url":"https://api.github.com/users/bot"}}]}'> "$out"
    ;;
  https://api.github.com/repos/acme/lab/releases/assets/42)
    [ "$accept_octet" -eq 1 ] || exit 24
    cp "$OOONANA_FAKE_RELEASE_TARBALL" "$out"
    ;;
  *)
    exit 25
    ;;
esac
EOF
chmod +x "$fake_bin/curl"

private_update="$(PATH="$fake_bin:$PATH" \
  OOONANA_REPO_TOKEN="fake-token" \
  OOONANA_FAKE_CURL_LOG="$fake_curl_log" \
  OOONANA_FAKE_RELEASE_TARBALL="$http_root/ooonana-package-repo.tar.gz" \
  OOONANA_SOURCES_DIR="$private_sources" \
  OOONANA_STATE_DIR="$private_state" \
  OOONANA_CACHE_DIR="$private_cache" \
  "$CLI" update 2>&1 || true)"
assert_contains "$private_update" "from 2 source(s)"
assert_contains "$(<"$fake_curl_log")" "https://api.github.com/repos/acme/lab/releases/tags/packages-latest auth=1 json=1"
assert_contains "$(<"$fake_curl_log")" "https://api.github.com/repos/acme/lab/releases/assets/42 auth=1"
[[ -f "$(cached_repo "$private_cache/repos/private")/index.tsv" ]] || fail "missing private release cached index"
[[ -f "$(cached_repo "$private_cache/repos/private")/nano.pkg" ]] || fail "missing private release cached pkg"

index_repo="$tmp/index-repo"
index_payload="$tmp/index-payload"
mkdir -p "$index_repo" "$index_payload/usr/share/indexed"
printf 'indexed payload\n' > "$index_payload/usr/share/indexed/payload.txt"
tar -C "$index_payload" -czf "$index_repo/indexed.tar.gz" .
index_archive_sha="$(sha256sum "$index_repo/indexed.tar.gz" | awk '{print $1}')"
cat > "$index_repo/indexed.pkg" <<EOF
OOONANA_PKG_ID="indexed"
OOONANA_PKG_VERSION="2.1.0"
OOONANA_PKG_KIND="archive"
OOONANA_PKG_SUMMARY="Indexed repo package"
OOONANA_PKG_DEPS=""
OOONANA_PKG_ARCHIVE="indexed.tar.gz"
OOONANA_PKG_SHA256="$index_archive_sha"
EOF
repo_index="$("$CLI" repo index "$index_repo")"
assert_contains "$repo_index" "indexed 1 package(s)"
assert_contains "$(<"$CLI")" 'index.tsv.tmp.$$'
assert_contains "$(<"$CLI")" 'SHA256SUMS.tmp.$$'
[[ -f "$index_repo/index.tsv" ]] || fail "missing repo index"
[[ -f "$index_repo/SHA256SUMS" ]] || fail "missing repo checksums"
assert_contains "$(<"$index_repo/index.tsv")" $'indexed\t2.1.0\tarchive\tIndexed repo package'
assert_contains "$(<"$index_repo/SHA256SUMS")" "indexed.pkg"
assert_contains "$(<"$index_repo/SHA256SUMS")" "indexed.tar.gz"

indexed_update="$(OOONANA_REPO_DIR="$index_repo" \
  OOONANA_CACHE_DIR="$tmp/index-cache" \
  "$CLI" update)"
assert_contains "$indexed_update" "synced 1 package(s)"
assert_contains "$(<"$tmp/index-cache/index.tsv")" "indexed"

awk '{ printf "%s\r\n", $0 }' "$index_repo/SHA256SUMS" >"$index_repo/SHA256SUMS.crlf"
mv "$index_repo/SHA256SUMS.crlf" "$index_repo/SHA256SUMS"
indexed_crlf_update="$(OOONANA_REPO_DIR="$index_repo" \
  OOONANA_CACHE_DIR="$tmp/index-crlf-cache" \
  "$CLI" update)"
assert_contains "$indexed_crlf_update" "synced 1 package(s)"

printf '# tamper\n' >> "$index_repo/indexed.pkg"
indexed_bad="$(OOONANA_REPO_DIR="$index_repo" \
  OOONANA_CACHE_DIR="$tmp/index-bad-cache" \
  "$CLI" update 2>&1 || true)"
assert_contains "$indexed_bad" "synced 1 package(s)"
assert_not_contains "$indexed_bad" "sha256 mismatch: indexed.pkg"

indexed_get_bad="$(OOONANA_REPO_DIR="$index_repo" \
  OOONANA_STATE_DIR="$tmp/index-bad-state" \
  OOONANA_CACHE_DIR="$tmp/index-bad-install-cache" \
  OOONANA_ROOT="$tmp/index-bad-root" \
  "$CLI" get indexed 2>&1 || true)"
assert_contains "$indexed_get_bad" "sha256 mismatch: indexed.pkg"

archive_only_repo="$tmp/archive-only-repo"
archive_only_payload="$tmp/archive-only-payload"
mkdir -p "$archive_only_repo" "$archive_only_payload/usr/share/archiveonly"
printf 'before\n' > "$archive_only_payload/usr/share/archiveonly/value.txt"
tar -C "$archive_only_payload" -czf "$archive_only_repo/archiveonly.tar.gz" .
cat > "$archive_only_repo/archiveonly.pkg" <<'EOF'
OOONANA_PKG_ID="archiveonly"
OOONANA_PKG_VERSION="1.0.0"
OOONANA_PKG_KIND="archive"
OOONANA_PKG_SUMMARY="Archive checksum only package"
OOONANA_PKG_DEPS=""
OOONANA_PKG_ARCHIVE="archiveonly.tar.gz"
EOF
"$CLI" repo index "$archive_only_repo" >/dev/null
rm -rf "$archive_only_payload"
mkdir -p "$archive_only_payload/usr/share/archiveonly"
printf 'after\n' > "$archive_only_payload/usr/share/archiveonly/value.txt"
tar -C "$archive_only_payload" -czf "$archive_only_repo/archiveonly.tar.gz" .
archive_only_bad="$(OOONANA_REPO_DIR="$archive_only_repo" \
  OOONANA_STATE_DIR="$tmp/archive-only-state" \
  OOONANA_CACHE_DIR="$tmp/archive-only-cache" \
  OOONANA_ROOT="$tmp/archive-only-root" \
  "$CLI" get archiveonly 2>&1 || true)"
assert_contains "$archive_only_bad" "sha256 mismatch: archiveonly.tar.gz"

dep_repo="$tmp/dep-repo"
mkdir -p "$dep_repo"
cat > "$dep_repo/libthing.pkg" <<'EOF'
OOONANA_PKG_ID="libthing"
OOONANA_PKG_VERSION="1.0.0"
OOONANA_PKG_KIND="lib"
OOONANA_PKG_SUMMARY="Shared thing library"
OOONANA_PKG_DEPS=""
EOF
cat > "$dep_repo/appthing.pkg" <<'EOF'
OOONANA_PKG_ID="appthing"
OOONANA_PKG_VERSION="1.0.0"
OOONANA_PKG_KIND="tool"
OOONANA_PKG_SUMMARY="App using thing library"
OOONANA_PKG_DEPS="libthing"
EOF
cat > "$dep_repo/branchleft.pkg" <<'EOF'
OOONANA_PKG_ID="branchleft"
OOONANA_PKG_VERSION="1.0.0"
OOONANA_PKG_KIND="tool"
OOONANA_PKG_SUMMARY="Left dependency branch"
OOONANA_PKG_DEPS="libthing"
EOF
cat > "$dep_repo/branchright.pkg" <<'EOF'
OOONANA_PKG_ID="branchright"
OOONANA_PKG_VERSION="1.0.0"
OOONANA_PKG_KIND="tool"
OOONANA_PKG_SUMMARY="Right dependency branch"
OOONANA_PKG_DEPS="libthing"
EOF
cat > "$dep_repo/diamond.pkg" <<'EOF'
OOONANA_PKG_ID="diamond"
OOONANA_PKG_VERSION="1.0.0"
OOONANA_PKG_KIND="profile"
OOONANA_PKG_SUMMARY="Diamond dependency profile"
OOONANA_PKG_DEPS="branchleft branchright"
EOF
cat > "$dep_repo/left.pkg" <<'EOF'
OOONANA_PKG_ID="left"
OOONANA_PKG_VERSION="1.0.0"
OOONANA_PKG_KIND="tool"
OOONANA_PKG_SUMMARY="Left side package"
OOONANA_PKG_DEPS=""
OOONANA_PKG_CONFLICTS="right"
EOF
cat > "$dep_repo/right.pkg" <<'EOF'
OOONANA_PKG_ID="right"
OOONANA_PKG_VERSION="1.0.0"
OOONANA_PKG_KIND="tool"
OOONANA_PKG_SUMMARY="Right side package"
OOONANA_PKG_DEPS=""
EOF
cat > "$dep_repo/cyclea.pkg" <<'EOF'
OOONANA_PKG_ID="cyclea"
OOONANA_PKG_VERSION="1.0.0"
OOONANA_PKG_KIND="tool"
OOONANA_PKG_SUMMARY="Cycle A"
OOONANA_PKG_DEPS="cycleb"
EOF
cat > "$dep_repo/cycleb.pkg" <<'EOF'
OOONANA_PKG_ID="cycleb"
OOONANA_PKG_VERSION="1.0.0"
OOONANA_PKG_KIND="tool"
OOONANA_PKG_SUMMARY="Cycle B"
OOONANA_PKG_DEPS="cyclea"
EOF
cat > "$dep_repo/apkcyclea.pkg" <<'EOF'
OOONANA_PKG_ID="apkcyclea"
OOONANA_PKG_VERSION="1.0.0"
OOONANA_PKG_KIND="apk"
OOONANA_PKG_SUMMARY="APK cycle A"
OOONANA_PKG_DEPS="apkcycleb"
EOF
cat > "$dep_repo/apkcycleb.pkg" <<'EOF'
OOONANA_PKG_ID="apkcycleb"
OOONANA_PKG_VERSION="1.0.0"
OOONANA_PKG_KIND="apk"
OOONANA_PKG_SUMMARY="APK cycle B"
OOONANA_PKG_DEPS="apkcyclea"
EOF
depends="$(OOONANA_REPO_DIR="$dep_repo" "$CLI" depends appthing)"
assert_contains "$depends" "appthing depends: libthing"
nodeps="$(OOONANA_REPO_DIR="$dep_repo" "$CLI" depends libthing)"
assert_contains "$nodeps" "libthing has no dependencies"
left_info="$(OOONANA_REPO_DIR="$dep_repo" "$CLI" show left)"
assert_contains "$left_info" "conflicts: right"

cycle_dry="$(OOONANA_REPO_DIR="$dep_repo" \
  OOONANA_STATE_DIR="$tmp/cycle-state-dry" \
  OOONANA_CACHE_DIR="$tmp/cycle-cache-dry" \
  OOONANA_ROOT="$tmp/cycle-root-dry" \
  "$CLI" get cyclea --dry-run 2>&1 || true)"
assert_contains "$cycle_dry" "dependency cycle:"
assert_contains "$cycle_dry" "cyclea cycleb cyclea"

apk_cycle_dry="$(OOONANA_REPO_DIR="$dep_repo" \
  OOONANA_STATE_DIR="$tmp/apk-cycle-state-dry" \
  OOONANA_CACHE_DIR="$tmp/apk-cycle-cache-dry" \
  OOONANA_ROOT="$tmp/apk-cycle-root-dry" \
  "$CLI" get apkcyclea --dry-run)"
assert_contains "$apk_cycle_dry" "dependency cycle tolerated: apkcyclea"
assert_contains "$apk_cycle_dry" "would install apkcycleb"
assert_contains "$apk_cycle_dry" "would install apkcyclea"

diamond_dry="$(OOONANA_REPO_DIR="$dep_repo" \
  OOONANA_STATE_DIR="$tmp/diamond-state-dry" \
  OOONANA_CACHE_DIR="$tmp/diamond-cache-dry" \
  OOONANA_ROOT="$tmp/diamond-root-dry" \
  "$CLI" get diamond --dry-run)"
[[ "$(printf '%s\n' "$diamond_dry" | grep -c '^would install libthing ')" -eq 1 ]] ||
  fail "dry-run planned shared dependency more than once"
assert_contains "$diamond_dry" "would install diamond"

OOONANA_REPO_DIR="$dep_repo" \
  OOONANA_STATE_DIR="$tmp/dep-state" \
  OOONANA_CACHE_DIR="$tmp/dep-cache" \
  OOONANA_ROOT="$tmp/dep-root" \
  "$CLI" get appthing >/dev/null
dep_remove_blocked="$(OOONANA_REPO_DIR="$dep_repo" \
  OOONANA_STATE_DIR="$tmp/dep-state" \
  OOONANA_CACHE_DIR="$tmp/dep-cache" \
  OOONANA_ROOT="$tmp/dep-root" \
  "$CLI" remove libthing --dry-run 2>&1 || true)"
assert_contains "$dep_remove_blocked" "required by installed package: appthing"
dep_remove_force="$(OOONANA_REPO_DIR="$dep_repo" \
  OOONANA_STATE_DIR="$tmp/dep-state" \
  OOONANA_CACHE_DIR="$tmp/dep-cache" \
  OOONANA_ROOT="$tmp/dep-root" \
  "$CLI" remove libthing --force --dry-run)"
assert_contains "$dep_remove_force" "would remove libthing"
dep_remove_batch="$(OOONANA_REPO_DIR="$dep_repo" \
  OOONANA_STATE_DIR="$tmp/dep-state" \
  OOONANA_CACHE_DIR="$tmp/dep-cache" \
  OOONANA_ROOT="$tmp/dep-root" \
  "$CLI" remove appthing libthing --dry-run)"
assert_contains "$dep_remove_batch" "would remove appthing"
assert_contains "$dep_remove_batch" "would remove libthing"

OOONANA_REPO_DIR="$dep_repo" \
  OOONANA_STATE_DIR="$tmp/conflict-state" \
  OOONANA_CACHE_DIR="$tmp/conflict-cache" \
  OOONANA_ROOT="$tmp/conflict-root" \
  "$CLI" get right >/dev/null
conflict_install="$(OOONANA_REPO_DIR="$dep_repo" \
  OOONANA_STATE_DIR="$tmp/conflict-state" \
  OOONANA_CACHE_DIR="$tmp/conflict-cache" \
  OOONANA_ROOT="$tmp/conflict-root" \
  "$CLI" get left --dry-run 2>&1 || true)"
assert_contains "$conflict_install" "left conflicts with installed package: right"

custom_repo="$tmp/custom-repo"
custom_root="$tmp/custom-root"
mkdir -p "$custom_repo/hooks" "$custom_root"
cat > "$custom_repo/demo.pkg" <<'EOF'
OOONANA_PKG_ID="demo"
OOONANA_PKG_VERSION="1.0.0"
OOONANA_PKG_KIND="tool"
OOONANA_PKG_SUMMARY="Demo hook package"
OOONANA_PKG_DEPS=""
OOONANA_PKG_COMPONENTS="hook-test"
OOONANA_PKG_NOTES="Test package"
EOF
cat > "$custom_repo/hooks/demo.install" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
mkdir -p "$OOONANA_ROOT/opt/demo"
printf 'demo\n' > "$OOONANA_ROOT/opt/demo/installed"
EOF
cat > "$custom_repo/hooks/demo.remove" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
rm -f "$OOONANA_ROOT/opt/demo/installed"
rmdir "$OOONANA_ROOT/opt/demo" 2>/dev/null || true
EOF
chmod +x "$custom_repo/hooks/demo.install" "$custom_repo/hooks/demo.remove"

hook_install="$(OOONANA_REPO_DIR="$custom_repo" \
  OOONANA_STATE_DIR="$tmp/custom-state" \
  OOONANA_CACHE_DIR="$tmp/custom-cache" \
  OOONANA_ROOT="$custom_root" \
  "$CLI" get demo)"
assert_contains "$hook_install" "running install hook demo"
assert_contains "$hook_install" "installed demo"
[[ "$(cat "$custom_root/opt/demo/installed")" == "demo" ]] || fail "install hook did not write file"

hook_remove="$(OOONANA_REPO_DIR="$custom_repo" \
  OOONANA_STATE_DIR="$tmp/custom-state" \
  OOONANA_CACHE_DIR="$tmp/custom-cache" \
  OOONANA_ROOT="$custom_root" \
  "$CLI" remove demo)"
assert_contains "$hook_remove" "running remove hook demo"
assert_contains "$hook_remove" "removed demo"
[[ ! -e "$custom_root/opt/demo/installed" ]] || fail "remove hook did not remove file"

archive_repo="$tmp/archive-repo"
archive_root="$tmp/archive-root"
mkdir -p "$archive_repo" "$archive_root" "$tmp/payload/usr/bin" "$tmp/payload/etc/ooonana" "$tmp/payload/usr/share/ca-certificates/mozilla"
cat > "$tmp/payload/usr/bin/hello-ooonana" <<'EOF'
#!/bin/sh
echo hello from ooonana
EOF
chmod +x "$tmp/payload/usr/bin/hello-ooonana"
printf 'archive-test\n' > "$tmp/payload/etc/ooonana/archive.txt"
unicode_cert="$(printf 'NetLock_Arany_=Class_Gold=_F\305\221tan\303\272s\303\255tv\303\241ny.crt')"
printf 'unicode-cert\n' > "$tmp/payload/usr/share/ca-certificates/mozilla/$unicode_cert"
tar -C "$tmp/payload" -czf "$archive_repo/hello.tar.gz" .
archive_sha="$(sha256sum "$archive_repo/hello.tar.gz" | awk '{print $1}')"
cat > "$archive_repo/hello.pkg" <<EOF
OOONANA_PKG_ID="hello"
OOONANA_PKG_VERSION="1.0.0"
OOONANA_PKG_KIND="archive"
OOONANA_PKG_SUMMARY="Hello archive package"
OOONANA_PKG_DEPS=""
OOONANA_PKG_ARCHIVE="hello.tar.gz"
OOONANA_PKG_SHA256="$archive_sha"
EOF

mkdir -p "$tmp/special-payload"
mkfifo "$tmp/special-payload/device"
tar -C "$tmp/special-payload" -czf "$archive_repo/special.tar.gz" .
special_sha="$(sha256sum "$archive_repo/special.tar.gz" | awk '{print $1}')"
cat > "$archive_repo/special.pkg" <<EOF
OOONANA_PKG_ID="special"
OOONANA_PKG_VERSION="1.0.0"
OOONANA_PKG_KIND="archive"
OOONANA_PKG_SUMMARY="Unsafe special file archive"
OOONANA_PKG_DEPS=""
OOONANA_PKG_ARCHIVE="special.tar.gz"
OOONANA_PKG_SHA256="$special_sha"
EOF
special_install="$(OOONANA_REPO_DIR="$archive_repo" \
  OOONANA_STATE_DIR="$tmp/special-state" \
  OOONANA_CACHE_DIR="$tmp/special-cache" \
  OOONANA_ROOT="$tmp/special-root" \
  "$CLI" get special 2>&1 || true)"
assert_contains "$special_install" "unsafe archive entry type in special: p"

mkdir -p "$tmp/hardlink-payload/usr/share/hardlink"
printf 'linked-data\n' > "$tmp/hardlink-payload/usr/share/hardlink/source"
ln "$tmp/hardlink-payload/usr/share/hardlink/source" \
  "$tmp/hardlink-payload/usr/share/hardlink/alias"
tar -C "$tmp/hardlink-payload" -czf "$archive_repo/hardlink.tar.gz" .
hardlink_sha="$(sha256sum "$archive_repo/hardlink.tar.gz" | awk '{print $1}')"
cat > "$archive_repo/hardlink.pkg" <<EOF
OOONANA_PKG_ID="hardlink"
OOONANA_PKG_VERSION="1.0.0"
OOONANA_PKG_KIND="archive"
OOONANA_PKG_SUMMARY="Safe hardlink archive"
OOONANA_PKG_DEPS=""
OOONANA_PKG_ARCHIVE="hardlink.tar.gz"
OOONANA_PKG_SHA256="$hardlink_sha"
EOF
OOONANA_REPO_DIR="$archive_repo" \
  OOONANA_STATE_DIR="$tmp/hardlink-state" \
  OOONANA_CACHE_DIR="$tmp/hardlink-cache" \
  OOONANA_ROOT="$tmp/hardlink-root" \
  "$CLI" get hardlink >/dev/null
[[ "$(cat "$tmp/hardlink-root/usr/share/hardlink/alias")" == "linked-data" ]] ||
  fail "safe archive hardlink was not installed"

python3 - "$archive_repo/unsafe-hardlink.tar.gz" <<'PY'
import tarfile
import sys

with tarfile.open(sys.argv[1], "w:gz") as archive:
    member = tarfile.TarInfo("./usr/share/hardlink/escape")
    member.type = tarfile.LNKTYPE
    member.linkname = "../../outside"
    archive.addfile(member)
PY
unsafe_hardlink_sha="$(sha256sum "$archive_repo/unsafe-hardlink.tar.gz" | awk '{print $1}')"
cat > "$archive_repo/unsafe-hardlink.pkg" <<EOF
OOONANA_PKG_ID="unsafe-hardlink"
OOONANA_PKG_VERSION="1.0.0"
OOONANA_PKG_KIND="archive"
OOONANA_PKG_SUMMARY="Unsafe hardlink archive"
OOONANA_PKG_DEPS=""
OOONANA_PKG_ARCHIVE="unsafe-hardlink.tar.gz"
OOONANA_PKG_SHA256="$unsafe_hardlink_sha"
EOF
unsafe_hardlink_install="$(OOONANA_REPO_DIR="$archive_repo" \
  OOONANA_STATE_DIR="$tmp/unsafe-hardlink-state" \
  OOONANA_CACHE_DIR="$tmp/unsafe-hardlink-cache" \
  OOONANA_ROOT="$tmp/unsafe-hardlink-root" \
  "$CLI" get unsafe-hardlink 2>&1 || true)"
assert_contains "$unsafe_hardlink_install" "unsafe archive hardlink in unsafe-hardlink: ../../outside"

archive_dry="$(OOONANA_REPO_DIR="$archive_repo" \
  OOONANA_STATE_DIR="$tmp/archive-state" \
  OOONANA_CACHE_DIR="$tmp/archive-cache" \
  OOONANA_ROOT="$archive_root" \
  "$CLI" get hello --dry-run)"
assert_contains "$archive_dry" "would unpack hello.tar.gz"

archive_sh_dry="$(OOONANA_REPO_DIR="$archive_repo" \
  OOONANA_STATE_DIR="$tmp/archive-sh-state" \
  OOONANA_CACHE_DIR="$tmp/archive-sh-cache" \
  OOONANA_ROOT="$tmp/archive-sh-root" \
  sh "$CLI" get hello --dry-run)"
assert_contains "$archive_sh_dry" "would unpack hello.tar.gz"

archive_install="$(OOONANA_REPO_DIR="$archive_repo" \
  OOONANA_STATE_DIR="$tmp/archive-state" \
  OOONANA_CACHE_DIR="$tmp/archive-cache" \
  OOONANA_ROOT="$archive_root" \
  "$CLI" get hello)"
assert_contains "$archive_install" "unpacked hello.tar.gz"
assert_contains "$archive_install" "installed hello"
[[ -x "$archive_root/usr/bin/hello-ooonana" ]] || fail "archive did not install executable"
[[ "$(cat "$archive_root/etc/ooonana/archive.txt")" == "archive-test" ]] || fail "archive did not install data"
[[ -f "$archive_root/usr/share/ca-certificates/mozilla/$unicode_cert" ]] || fail "archive did not install unicode filename"
[[ -f "$tmp/archive-state/files/hello.list" ]] || fail "missing archive file manifest"
assert_not_contains "$(<"$tmp/archive-state/files/hello.list")" '\305'

archive_files="$(OOONANA_REPO_DIR="$archive_repo" \
  OOONANA_STATE_DIR="$tmp/archive-state" \
  OOONANA_CACHE_DIR="$tmp/archive-cache" \
  OOONANA_ROOT="$archive_root" \
  "$CLI" files hello)"
assert_contains "$archive_files" "/usr/bin/hello-ooonana"
assert_contains "$archive_files" "/etc/ooonana/archive.txt"
assert_contains "$archive_files" "/usr/share/ca-certificates/mozilla/$unicode_cert"

archive_verify="$(OOONANA_REPO_DIR="$archive_repo" \
  OOONANA_STATE_DIR="$tmp/archive-state" \
  OOONANA_CACHE_DIR="$tmp/archive-cache" \
  OOONANA_ROOT="$archive_root" \
  "$CLI" verify hello)"
assert_contains "$archive_verify" "verify ok hello"
archive_check="$(OOONANA_REPO_DIR="$archive_repo" \
  OOONANA_STATE_DIR="$tmp/archive-state" \
  OOONANA_CACHE_DIR="$tmp/archive-cache" \
  OOONANA_ROOT="$archive_root" \
  "$CLI" check)"
assert_contains "$archive_check" "check ok hello"

rm -f "$archive_root/usr/bin/hello-ooonana"
archive_verify_bad="$(OOONANA_REPO_DIR="$archive_repo" \
  OOONANA_STATE_DIR="$tmp/archive-state" \
  OOONANA_CACHE_DIR="$tmp/archive-cache" \
  OOONANA_ROOT="$archive_root" \
  "$CLI" verify hello 2>&1 || true)"
assert_contains "$archive_verify_bad" "missing /usr/bin/hello-ooonana"

archive_fix_dry="$(OOONANA_REPO_DIR="$archive_repo" \
  OOONANA_STATE_DIR="$tmp/archive-state" \
  OOONANA_CACHE_DIR="$tmp/archive-cache" \
  OOONANA_ROOT="$archive_root" \
  "$CLI" fix hello --dry-run 2>&1)"
assert_contains "$archive_fix_dry" "would update repos"
assert_contains "$archive_fix_dry" "missing /usr/bin/hello-ooonana"
assert_contains "$archive_fix_dry" "would reinstall hello"

archive_fix="$(OOONANA_REPO_DIR="$archive_repo" \
  OOONANA_STATE_DIR="$tmp/archive-state" \
  OOONANA_CACHE_DIR="$tmp/archive-cache" \
  OOONANA_ROOT="$archive_root" \
  "$CLI" fix hello 2>&1)"
assert_contains "$archive_fix" "ooonana repo: synced"
assert_contains "$archive_fix" "fixed hello"
[[ -x "$archive_root/usr/bin/hello-ooonana" ]] || fail "fix did not reinstall executable"

archive_remove="$(OOONANA_REPO_DIR="$archive_repo" \
  OOONANA_STATE_DIR="$tmp/archive-state" \
  OOONANA_CACHE_DIR="$tmp/archive-cache" \
  OOONANA_ROOT="$archive_root" \
  "$CLI" remove hello)"
assert_contains "$archive_remove" "removed archive files hello"
assert_contains "$archive_remove" "removed hello"
[[ ! -e "$archive_root/usr/bin/hello-ooonana" ]] || fail "archive remove left executable"
[[ ! -e "$archive_root/etc/ooonana/archive.txt" ]] || fail "archive remove left data"
[[ ! -e "$archive_root/usr/share/ca-certificates/mozilla/$unicode_cert" ]] || fail "archive remove left unicode filename"

cat > "$archive_repo/bad.pkg" <<'EOF'
OOONANA_PKG_ID="bad"
OOONANA_PKG_VERSION="1.0.0"
OOONANA_PKG_KIND="archive"
OOONANA_PKG_SUMMARY="Bad archive package"
OOONANA_PKG_DEPS=""
OOONANA_PKG_ARCHIVE="hello.tar.gz"
OOONANA_PKG_SHA256="badbad"
EOF
bad_install="$(OOONANA_REPO_DIR="$archive_repo" \
  OOONANA_STATE_DIR="$tmp/bad-state" \
  OOONANA_CACHE_DIR="$tmp/bad-cache" \
  OOONANA_ROOT="$tmp/bad-root" \
  "$CLI" get bad 2>&1 || true)"
assert_contains "$bad_install" "sha256 mismatch: bad"

upgrade_repo="$tmp/upgrade-repo"
upgrade_root="$tmp/upgrade-root"
upgrade_state="$tmp/upgrade-state"
upgrade_cache="$tmp/upgrade-cache"
mkdir -p "$upgrade_repo" "$upgrade_root" "$tmp/upgrade-payload/usr/share/updemo"
printf 'one\n' > "$tmp/upgrade-payload/usr/share/updemo/version.txt"
tar -C "$tmp/upgrade-payload" -czf "$upgrade_repo/updemo.tar.gz" .
upgrade_sha="$(sha256sum "$upgrade_repo/updemo.tar.gz" | awk '{print $1}')"
cat > "$upgrade_repo/updemo.pkg" <<EOF
OOONANA_PKG_ID="updemo"
OOONANA_PKG_VERSION="1.0.0"
OOONANA_PKG_KIND="archive"
OOONANA_PKG_SUMMARY="Upgrade demo package"
OOONANA_PKG_DEPS=""
OOONANA_PKG_ARCHIVE="updemo.tar.gz"
OOONANA_PKG_SHA256="$upgrade_sha"
EOF
# The network fetcher creates private cache entries via mktemp.
chmod 0600 "$upgrade_repo/updemo.pkg"
OOONANA_REPO_DIR="$upgrade_repo" \
  OOONANA_STATE_DIR="$upgrade_state" \
  OOONANA_CACHE_DIR="$upgrade_cache" \
  OOONANA_ROOT="$upgrade_root" \
  "$CLI" get updemo >/dev/null
[[ "$(stat -c %a "$upgrade_state/installed/updemo.pkg")" == 644 ]] || fail "installed metadata unreadable by desktop"
[[ "$(stat -c %a "$upgrade_repo/updemo.pkg")" == 600 ]] || fail "install changed private source permissions"

rm -rf "$tmp/upgrade-payload"
mkdir -p "$tmp/upgrade-payload/usr/share/updemo"
printf 'two\n' > "$tmp/upgrade-payload/usr/share/updemo/version.txt"
tar -C "$tmp/upgrade-payload" -czf "$upgrade_repo/updemo.tar.gz" .
upgrade_sha="$(sha256sum "$upgrade_repo/updemo.tar.gz" | awk '{print $1}')"
cat > "$upgrade_repo/updemo.pkg" <<EOF
OOONANA_PKG_ID="updemo"
OOONANA_PKG_VERSION="2.0.0"
OOONANA_PKG_KIND="archive"
OOONANA_PKG_SUMMARY="Upgrade demo package"
OOONANA_PKG_DEPS=""
OOONANA_PKG_ARCHIVE="updemo.tar.gz"
OOONANA_PKG_SHA256="$upgrade_sha"
EOF

upgradeable="$(OOONANA_REPO_DIR="$upgrade_repo" \
  OOONANA_STATE_DIR="$upgrade_state" \
  OOONANA_CACHE_DIR="$upgrade_cache" \
  OOONANA_ROOT="$upgrade_root" \
  "$CLI" list --upgradeable)"
assert_contains "$upgradeable" "updemo 1.0.0 -> 2.0.0"

upgrade_dry="$(OOONANA_REPO_DIR="$upgrade_repo" \
  OOONANA_STATE_DIR="$upgrade_state" \
  OOONANA_CACHE_DIR="$upgrade_cache" \
  OOONANA_ROOT="$upgrade_root" \
  "$CLI" upgrade --dry-run)"
assert_contains "$upgrade_dry" "would upgrade updemo 1.0.0 -> 2.0.0"

upgrade_declined="$(OOONANA_REPO_DIR="$upgrade_repo" \
  OOONANA_STATE_DIR="$upgrade_state" \
  OOONANA_CACHE_DIR="$upgrade_cache" \
  OOONANA_ROOT="$upgrade_root" \
  OOONANA_TEST_ANSWER=n tty_package_command 80 sh -c '"$1" upgrade updemo | cat > "$2"' \
  sh "$CLI" "$tmp/upgrade-redirected.log")"
assert_contains "$upgrade_declined" "Continue? [y/N]"
assert_contains "$upgrade_declined" "Cancelled."
assert_contains "$(<"$upgrade_state/installed/updemo.pkg")" 'OOONANA_PKG_VERSION="1.0.0"'

# Reproduce an existing record created by the older CLI.
chmod 0600 "$upgrade_state/installed/updemo.pkg"
upgrade_run="$(OOONANA_REPO_DIR="$upgrade_repo" \
  OOONANA_STATE_DIR="$upgrade_state" \
  OOONANA_CACHE_DIR="$upgrade_cache" \
  OOONANA_ROOT="$upgrade_root" \
  tty_package_command 80 "$CLI" upgrade)"
assert_contains "${upgrade_run%%Selected update candidates*}" "Checking 100%  1/1"
assert_contains "${upgrade_run%%Selected update candidates*}" "Planning upgrade"
assert_contains "$upgrade_run" "Applying 100%"
assert_contains "$upgrade_run" "upgraded updemo 1.0.0 -> 2.0.0"
[[ "$(stat -c %a "$upgrade_state/installed/updemo.pkg")" == 644 ]] || fail "upgrade retained private record permissions"
[[ "$(stat -c %a "$upgrade_repo/updemo.pkg")" == 600 ]] || fail "upgrade changed private source permissions"
[[ "$(cat "$upgrade_root/usr/share/updemo/version.txt")" == "two" ]] || fail "upgrade did not replace package files"
assert_contains "$(<"$upgrade_state/installed/updemo.pkg")" 'OOONANA_PKG_VERSION="2.0.0"'

cat > "$upgrade_repo/updemo.pkg" <<'EOF'
OOONANA_PKG_ID="updemo"
OOONANA_PKG_VERSION="3.0.0"
OOONANA_PKG_KIND="archive"
OOONANA_PKG_SUMMARY="Upgrade demo package"
OOONANA_PKG_DEPS=""
OOONANA_PKG_ARCHIVE="updemo.tar.gz"
OOONANA_PKG_SHA256="badbad"
EOF
upgrade_bad="$(OOONANA_REPO_DIR="$upgrade_repo" \
  OOONANA_STATE_DIR="$upgrade_state" \
  OOONANA_CACHE_DIR="$upgrade_cache" \
  OOONANA_ROOT="$upgrade_root" \
  "$CLI" upgrade updemo 2>&1 || true)"
assert_contains "$upgrade_bad" "sha256 mismatch: updemo"
[[ "$(cat "$upgrade_root/usr/share/updemo/version.txt")" == "two" ]] || fail "failed upgrade damaged installed files"
assert_contains "$(<"$upgrade_state/installed/updemo.pkg")" 'OOONANA_PKG_VERSION="2.0.0"'

cat > "$upgrade_repo/updemo.pkg" <<EOF
OOONANA_PKG_ID="updemo"
OOONANA_PKG_VERSION="1.0.0"
OOONANA_PKG_KIND="archive"
OOONANA_PKG_SUMMARY="Older demo package"
OOONANA_PKG_DEPS=""
OOONANA_PKG_ARCHIVE="updemo.tar.gz"
OOONANA_PKG_SHA256="$upgrade_sha"
EOF
downgrade_list="$(OOONANA_REPO_DIR="$upgrade_repo" \
  OOONANA_STATE_DIR="$upgrade_state" \
  OOONANA_CACHE_DIR="$upgrade_cache" \
  OOONANA_ROOT="$upgrade_root" \
  "$CLI" list --upgradeable)"
[[ -z "$downgrade_list" ]] || fail "older repo version listed as upgradeable: $downgrade_list"
downgrade_all="$(OOONANA_REPO_DIR="$upgrade_repo" \
  OOONANA_STATE_DIR="$upgrade_state" \
  OOONANA_CACHE_DIR="$upgrade_cache" \
  OOONANA_ROOT="$upgrade_root" \
  "$CLI" upgrade --dry-run)"
assert_contains "$downgrade_all" "no upgrades"
downgrade_explicit="$(OOONANA_REPO_DIR="$upgrade_repo" \
  OOONANA_STATE_DIR="$upgrade_state" \
  OOONANA_CACHE_DIR="$upgrade_cache" \
  OOONANA_ROOT="$upgrade_root" \
  "$CLI" upgrade updemo --dry-run)"
assert_contains "$downgrade_explicit" "installed version newer updemo 2.0.0 > 1.0.0"

choice_builtin="$tmp/choice-builtin"
choice_two="$tmp/choice-two"
choice_three="$tmp/choice-three"
choice_sources="$tmp/choice-sources"
mkdir -p "$choice_builtin" "$choice_two" "$choice_three" "$choice_sources"
for spec in "$choice_builtin:1.0.0" "$choice_two:2.0.0" "$choice_three:3.0.0"; do
  repo_path="${spec%:*}"
  repo_version="${spec##*:}"
  cat >"$repo_path/choice.pkg" <<EOF
OOONANA_PKG_ID="choice"
OOONANA_PKG_VERSION="$repo_version"
OOONANA_PKG_KIND="profile"
OOONANA_PKG_SUMMARY="Repository choice $repo_version"
OOONANA_PKG_DEPS=""
EOF
done
cat >"$choice_sources/two.repo" <<EOF
OOONANA_REPO_NAME="two"
OOONANA_REPO_URI="$choice_two"
EOF
cat >"$choice_sources/three.repo" <<EOF
OOONANA_REPO_NAME="three"
OOONANA_REPO_URI="$choice_three"
EOF
choice_show="$(OOONANA_REPO_DIR="$choice_builtin" \
  OOONANA_SOURCES_DIR="$choice_sources" \
  OOONANA_STATE_DIR="$tmp/choice-state" \
  OOONANA_CACHE_DIR="$tmp/choice-cache" \
  OOONANA_ROOT="$tmp/choice-root" \
  "$CLI" show choice)"
assert_contains "$choice_show" "version: 3.0.0"
assert_contains "$choice_show" "Repository choice 3.0.0"
choice_update="$(OOONANA_REPO_DIR="$choice_builtin" \
  OOONANA_SOURCES_DIR="$choice_sources" \
  OOONANA_STATE_DIR="$tmp/choice-state" \
  OOONANA_CACHE_DIR="$tmp/choice-cache" \
  OOONANA_ROOT="$tmp/choice-root" \
  "$CLI" update)"
assert_contains "$choice_update" "synced 1 package(s)"
choice_list="$(OOONANA_REPO_DIR="$choice_builtin" \
  OOONANA_SOURCES_DIR="$choice_sources" \
  OOONANA_STATE_DIR="$tmp/choice-state" \
  OOONANA_CACHE_DIR="$tmp/choice-cache" \
  OOONANA_ROOT="$tmp/choice-root" \
  "$CLI" list)"
assert_contains "$choice_list" "choice         3.0.0"
[[ "$(printf '%s\n' "$choice_list" | grep -c '^choice')" -eq 1 ]] || fail "choice listed more than once"

printf 'ok ooonana-pkg\n'
