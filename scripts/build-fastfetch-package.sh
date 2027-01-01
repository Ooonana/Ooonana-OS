#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/scripts/lib/common.sh"
[[ "$#" -eq 2 && "$1" == --out-dir && -n "$2" ]] || ooonana_die 'usage: build-fastfetch-package.sh --out-dir PATH'
out="$2"
release=2.74.0
version="$release-r0.ooonana1"
archive="archives/fastfetch-$version.tar.gz"
# Official x86_64 musl distribution, kept locally for offline builds.
# https://github.com/fastfetch-cli/fastfetch/releases/download/2.74.0/fastfetch-musl-amd64.tar.gz
source_file="$ROOT/packages/fastfetch/upstream/fastfetch-musl-amd64-$release.tar.gz"
printf '%s  %s\n' 7a86698a74cdcfc6f8c9a72f6b334dde0d087af44cb4951727a3d0457f3eac0c "$source_file" |
  sha256sum -c - >/dev/null
stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
mkdir -p "$out/archives"
tar -xzf "$source_file" --strip-components=1 -C "$stage" fastfetch-musl-amd64/usr
install -D -m 0644 "$ROOT/packages/fastfetch/config.jsonc" "$stage/etc/xdg/fastfetch/config.jsonc"
install -D -m 0644 "$ROOT/packages/ooonana/usr/share/ooonana/logo.txt" "$stage/usr/share/fastfetch/ooonana.txt"
find "$stage" -type d -exec chmod 0755 {} +
find "$stage" -type f -exec chmod 0644 {} +
chmod 0755 "$stage/usr/bin/fastfetch" "$stage/usr/bin/flashfetch"
ooonana_tar_gzip_atomic "$out/$archive" --sort=name --mtime=@0 --numeric-owner --owner=0 --group=0 \
  --pax-option=delete=atime,delete=ctime -C "$stage" -cf - .
checksum="$(sha256sum "$out/$archive" | awk '{print $1}')"
cat >"$out/fastfetch.pkg" <<EOF
OOONANA_PKG_ID="fastfetch"
OOONANA_PKG_VERSION="$version"
OOONANA_PKG_KIND="archive"
OOONANA_PKG_SUMMARY="Fastfetch system information with Ooonana logo and native package count"
OOONANA_PKG_DEPS="musl"
OOONANA_PKG_ARCHIVE="$archive"
OOONANA_PKG_SHA256="$checksum"
OOONANA_PKG_NOTES="Official Fastfetch $release for x86_64 musl with Ooonana system defaults"
EOF
