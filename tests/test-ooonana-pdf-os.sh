#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILDER="$ROOT/scripts/build-ooonana-pdf-os.sh"
INJECTOR="$ROOT/scripts/inject-ooonana-pdf-root.sh"
PDF="$ROOT/docs/ooonana.pdf"
VM_TEST="$ROOT/scripts/test-ooonana-pdf-vm.js"

fail() {
  printf 'FAIL: %s\n' "$*" >&2
  exit 1
}

assert_contains() {
  local haystack="$1"
  local needle="$2"
  [[ "$haystack" == *"$needle"* ]] || fail "missing: $needle"
}

[[ -x "$BUILDER" ]] || fail "missing executable PDF OS builder"
[[ -x "$INJECTOR" ]] || fail "missing executable PDF root injector"
[[ -f "$VM_TEST" ]] || fail "missing PDF VM boot test"

help="$(bash "$BUILDER" --help)"
assert_contains "$help" "Build bootable Ooonana OS PDF"
assert_contains "$help" "docs/ooonana.pdf"
assert_contains "$help" "linuxpdf is GPLv3"
assert_contains "$help" "--prepare-only"
assert_contains "$help" "--lite"
assert_contains "$(<"$INJECTOR")" 'exec sudo bash "$0" "$TARGET_ROOT"'
assert_contains "$(<"$BUILDER")" "OOONANA_FRAMEBUFFER_CACHE"
assert_contains "$(<"$BUILDER")" "OOONANA_AMBER_PALETTE"
assert_contains "$(<"$BUILDER")" "OOONANA_MONO_FRAMEBUFFER"
assert_contains "$(<"$BUILDER")" "OOONANA_INDIRECT_WIDGETS"
assert_contains "$(<"$BUILDER")" "OOONANA_SERIAL_TERMINAL_LAYOUT"
assert_contains "$(<"$BUILDER")" "OOONANA_SERIAL_TERMINAL"
assert_contains "$(<"$BUILDER")" "OOONANA_SERIAL_CONSOLE_WRITE"
assert_contains "$(<"$BUILDER")" "OOONANA_BOOT_MESSAGE"
assert_contains "$(<"$BUILDER")" "OOONANA_VM_BATCH"
assert_contains "$(<"$BUILDER")" "OOONANA_TERMINAL_RENDER_BATCH"
assert_contains "$(<"$BUILDER")" "OOONANA_INTERACTIVE_ECHO"
assert_contains "$(<"$BUILDER")" "serial_output && vm_boot_complete"
assert_contains "$(<"$BUILDER")" "OOONANA_BOOT_HEARTBEAT"
assert_contains "$(<"$BUILDER")" "vm_boot_complete ? 2 : 8"
assert_contains "$(<"$BUILDER")" "Starting JavaScript..."
assert_contains "$(<"$BUILDER")" "terminal_write(str, true)"
assert_contains "$(<"$BUILDER")" "loglevel=7 ignore_loglevel"
assert_contains "$(<"$BUILDER")" "OOONANA_PDF_LITE_GENERATOR"
assert_contains "$(<"$BUILDER")" "gen_pdf_lite.py"
assert_contains "$(<"$BUILDER")" '"key_input"'
[[ "$(<"$BUILDER")" != *'Type command, press Enter'* ]] || fail "redundant input hint returned"
assert_contains "$(<"$BUILDER")" 'scripts/generate-ooonana-pdf-shell.py'
if command -v node >/dev/null 2>&1; then
  PYTHONDONTWRITEBYTECODE=1 python3 "$ROOT/tests/test-pdf-runtime.py"
fi
if python3 -c 'import pdfrw' >/dev/null 2>&1; then
  PYTHONDONTWRITEBYTECODE=1 python3 "$ROOT/tests/test-pdf-shell-ui.py"
else
  printf 'SKIP pdf-shell-ui: pdfrw unavailable\n'
fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

dry="$(bash "$BUILDER" --work-dir "$tmp/work" --out "$tmp/ooonana.pdf" --dry-run --force)"
assert_contains "$dry" "would build Ooonana OS PDF"
assert_contains "$dry" "git clone"
assert_contains "$dry" "OOONANA_SOURCE_ROOT="
assert_contains "$dry" "OOONANA_PDF_BITS="
assert_contains "$dry" "cp -f"

lite_dry="$(bash "$BUILDER" --work-dir "$tmp/lite-work" --dry-run --lite --force)"
assert_contains "$lite_dry" "ooonana-lite.pdf"
assert_contains "$lite_dry" "lite: 1"
assert_contains "$lite_dry" "OOONANA_PDF_LITE=1"

rootfs="$tmp/rootfs"
mkdir -p "$rootfs/bin" "$rootfs/usr/bin"
printf 'riscv-busybox\n' > "$rootfs/bin/busybox"
mkdir -p "$rootfs/sbin"
ln -s ../bin/busybox "$rootfs/sbin/init"
chmod 0755 "$rootfs/bin/busybox"
ln -s busybox "$rootfs/bin/sh"
ln -s ../../bin/busybox "$rootfs/usr/bin/clear"
inject="$(bash "$INJECTOR" "$rootfs")"
[[ ! -L "$rootfs/sbin/init" ]] || fail "injected init remains symlink"
assert_contains "$inject" "injected Ooonana PDF rootfs"
[[ "$(<"$rootfs/bin/busybox")" == "riscv-busybox" ]] || fail "package overlay replaced target busybox"
[[ ! -L "$rootfs/usr/bin/clear" ]] || fail "clear shim remained a busybox symlink"
[[ -x "$rootfs/usr/bin/ooonana" ]] || fail "missing injected ooonana CLI"
[[ -x "$rootfs/usr/bin/ooonana-pkg" ]] || fail "missing real package backend"
[[ ! -d "$rootfs/usr/lib/ooonana/ui" ]] || fail "PDF contains GTK desktop payload"
[[ ! -d "$rootfs/usr/lib/ooonana/ai" ]] || fail "PDF contains unused Python AI payload"
[[ ! -d "$rootfs/usr/share/icons" ]] || fail "PDF contains unused desktop icons"
[[ -s "$rootfs/etc/ooonana/pdf-runtime-seeds" ]] || fail "missing RAM runtime seed list"
[[ -s "$rootfs/usr/share/ooonana/pdf-seed.tar" ]] || fail "missing sequential RAM seed archive"
mkdir -p "$tmp/seeds"
tar -xf "$rootfs/usr/share/ooonana/pdf-seed.tar" -C "$tmp/seeds"
cmp "$rootfs/bin/busybox" "$tmp/seeds/bin/busybox" || fail "RAM shell bytes changed"
[[ -L "$tmp/seeds/bin/sh" ]] || fail "RAM shell link lost"
cmp "$rootfs/usr/bin/ooonana-pkg" "$tmp/seeds/usr/bin/ooonana-pkg" || fail "RAM backend changed"
cmp "$rootfs/usr/share/ooonana/pdf-help/packages" "$tmp/seeds/help/packages" || fail "RAM help changed"
cmp "$rootfs/usr/lib/ooonana/repo/base.pkg" "$tmp/seeds/state/installed/base.pkg" || fail "RAM package state changed"
[[ -s "$rootfs/usr/share/ooonana/pdf-help/packages" ]] || fail "missing extracted package help"
[[ "$(find "$rootfs/usr/lib/ooonana/repo" -name '*.pkg' | wc -l)" -eq 1 ]] || fail "PDF includes unsupported package bundles"
cmp "$ROOT/packages/ooonana/usr/bin/ooonana" "$rootfs/usr/bin/ooonana-pkg" || fail "PDF changes package verification backend"
[[ -x "$rootfs/sbin/init" ]] || fail "missing injected init"
[[ -f "$rootfs/usr/share/ooonana/logo.txt" ]] || fail "missing injected logo"
[[ -f "$rootfs/etc/os-release" ]] || fail "missing injected os-release"
assert_contains "$(<"$rootfs/sbin/init")" "OOONANA_PDF_BOOT_OK"
assert_contains "$(<"$rootfs/sbin/init")" "stty cols 80 rows 30"
assert_contains "$(<"$rootfs/sbin/init")" 'export OOONANA_SOURCES_DIR=/run/ooonana/sources.d'
assert_contains "$(<"$rootfs/sbin/init")" 'export OOONANA_CACHE_DIR=/run/ooonana/cache'
[[ -f "$rootfs/etc/ooonana/pdf-source-seeds" ]] || fail "missing source seed list"
assert_contains "$(<"$rootfs/sbin/init")" 'PDF Minimal 0.6 | pkg $OOONANA_PDF_PACKAGE_MANAGER'
assert_contains "$(<"$rootfs/sbin/init")" "exec </dev/hvc0 >/dev/hvc0 2>&1"
assert_contains "$(<"$rootfs/sbin/init")" "--- Ooonana userspace ready ---"
assert_contains "$(<"$rootfs/sbin/init")" 'guest_shell=/run/ooonana/bin/sh'
assert_contains "$(<"$rootfs/sbin/init")" 'su -p -s "$guest_shell" ooonana'
grep -qx 'ooonana:x:1000:1000:Ooonana Live User:/home/ooonana:/bin/sh' "$rootfs/etc/passwd" ||
  fail 'PDF guest profile missing'
[[ "$(stat -c %a "$rootfs/etc/shadow")" == 600 ]] || fail 'PDF shadow mode incorrect'
assert_contains "$(<"$rootfs/root/.profile")" "ooonana help packages"
assert_contains "$(<"$rootfs/root/.profile")" "ooonana ai status"
assert_contains "$(<"$rootfs/etc/os-release")" 'PRETTY_NAME="Ooonana OS PDF Minimal"'
assert_contains "$(<"$rootfs/etc/os-release")" 'VERSION_ID="0.6-pdf"'
[[ -f "$rootfs/etc/ooonana/pdf-release" ]] || fail "missing PDF release metadata"
core_version="$(sh "$ROOT/packages/ooonana/usr/bin/ooonana" version | awk '{print $2}')"
assert_contains "$(<"$rootfs/etc/ooonana/pdf-release")" "OOONANA_PDF_PACKAGE_MANAGER=\"$core_version\""
assert_contains "$(<"$rootfs/etc/ooonana/pdf-release")" 'OOONANA_PDF_VERSION="0.6"'

native="$tmp/initramfs-root"
cp -a "$rootfs" "$native"
printf '%s\n' 'OOONANA_REPO_URI="file:///user-repo"' >"$native/etc/ooonana/sources.d/custom.repo"
bash "$INJECTOR" "$native" --initramfs >/dev/null
[[ -f "$native/etc/ooonana/pdf-initramfs" ]] || fail "native initramfs layout was not selected"
[[ ! -e "$native/usr/share/ooonana/pdf-seed.tar" ]] || fail "native initramfs duplicates the shell and packages"
[[ ! -e "$native/etc/ooonana/sources.d/extras1.repo" ]] || fail "desktop package source leaked into PDF"
[[ -f "$native/etc/ooonana/sources.d/custom.repo" ]] || fail "explicit PDF package source was dropped"
cmp "$rootfs/bin/busybox" "$native/bin/busybox" || fail "native shell bytes changed"
cmp "$rootfs/usr/bin/ooonana-pkg" "$native/usr/bin/ooonana-pkg" || fail "native package backend changed"
cmp "$rootfs/usr/lib/ooonana/repo/SHA256SUMS" "$native/usr/lib/ooonana/repo/SHA256SUMS" ||
  fail "native repository trust inputs changed"
for metadata in index.tsv SHA256SUMS; do
  [[ "$(stat -c %a "$rootfs/usr/lib/ooonana/repo/$metadata")" == 644 &&
     "$(stat -c %a "$native/usr/lib/ooonana/repo/$metadata")" == 644 ]] ||
    fail "guest cannot read root-owned catalog file: $metadata"
done
[[ -f "$rootfs/usr/share/ooonana/pdf-seed.tar" ]] || fail "legacy boot seed was removed"

# Translate fixed guest paths into the fixture and detect normal CLI fallback.
mkdir -p "$native/run/ooonana/"{cache,sources.d,state/installed}
cp "$native/usr/lib/ooonana/repo/base.pkg" "$native/run/ooonana/state/installed/"
printf '#!/bin/sh\nprintf "full backend\\n"\n' >"$tmp/pdf-full-backend"
sed -e "s|/run/ooonana|$native/run/ooonana|g" \
    -e "s|/etc/ooonana/pdf-initramfs|$native/etc/ooonana/pdf-initramfs|g" \
    -e "s|/usr/lib/ooonana/repo|$native/usr/lib/ooonana/repo|g" \
    -e "s|/usr/bin/ooonana-pkg|$tmp/pdf-full-backend|g" \
    "$native/usr/bin/ooonana" >"$tmp/pdf-cli"
pdf_list() {
  OOONANA_ROOT="$native/run/ooonana/session" \
  OOONANA_REPO_DIR="$native/usr/lib/ooonana/repo" \
  OOONANA_CACHE_DIR="$native/run/ooonana/cache" \
  OOONANA_STATE_DIR="$native/run/ooonana/state" \
  OOONANA_SOURCES_DIR="$native/run/ooonana/sources.d" sh "$tmp/pdf-cli" list
}
expected="$(printf '%-14s %-8s %-10s %s' base 0.1.0 installed 'Ooonana scratch base system')"
[[ "$(pdf_list)" == "$expected" ]] || fail "standalone PDF list does not use the embedded catalog"
cp "$native/etc/ooonana/sources.d/custom.repo" "$native/run/ooonana/sources.d/"
[[ "$(pdf_list)" == 'full backend' ]] || fail "PDF list ignored configured source"
rm "$native/run/ooonana/sources.d/custom.repo"
[[ "$(OOONANA_REQUIRE_SIGNED_REPOS=1 pdf_list)" == 'full backend' ]] || fail "PDF list ignored signature policy"
touch "$native/run/ooonana/cache/index.tsv"
[[ "$(pdf_list)" == 'full backend' ]] || fail "PDF list ignored refreshed catalog"
rm "$native/run/ooonana/cache/index.tsv"
printf '# modified\n' >>"$native/usr/lib/ooonana/repo/base.pkg"
[[ "$(pdf_list)" == 'full backend' ]] || fail "PDF list trusted modified metadata"

if [[ -f "$PDF" ]]; then
  head="$(LC_ALL=C head -c 5 "$PDF")"
  [[ "$head" == "%PDF-" ]] || fail "bad OS PDF header"
  pdf_text="$(LC_ALL=C strings "$PDF")"
  assert_contains "$pdf_text" "OoonanaPDF"
  assert_contains "$pdf_text" "Ooonana OS in PDF"
fi

printf 'ok ooonana-pdf-os\n'
