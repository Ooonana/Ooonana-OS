#!/usr/bin/env bash
# Prepare an isolated native PDF root and pack one copy of its userspace.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/scripts/lib/common.sh"

[[ $# -eq 2 && -x "$1/bin/busybox" ]] || ooonana_die "usage: $0 RUNTIME_ROOTFS OUTPUT_CPIO"
[[ "$(id -u)" -eq 0 ]] || ooonana_die "initramfs packing requires root for the console node"
command -v cpio >/dev/null || ooonana_die "cpio is required to pack the native PDF"
temporary="$(mktemp -d)"
trap 'rm -rf -- "$temporary"' EXIT
staging="$temporary/rootfs"
mkdir -p "$staging"
cp -a -- "$1/." "$staging/"
bash "$ROOT/scripts/inject-ooonana-pdf-root.sh" "$staging" --initramfs
mkdir -p "$staging/dev"
if [[ ! -c "$staging/dev/console" || -L "$staging/dev/console" ]]; then
  rm -f -- "$staging/dev/console"
  mknod -m 0600 "$staging/dev/console" c 5 1
fi

write_initramfs() (
  cd "$staging"
  find . -print0 | LC_ALL=C sort -z | cpio --quiet --null -o -H newc --reproducible
)

ooonana_write_atomic "$2" write_initramfs
