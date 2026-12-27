#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/build-storage.sh
source "$SCRIPT_DIR/lib/build-storage.sh"

if [[ "$(id -u)" != 0 ]]; then
  printf 'run-iso-build-wsl: root required for ext4 staging\n' >&2
  exit 1
fi
public_cursor=0
use_personal_cursor=0
release_args=()
for argument in "$@"; do
  case "$argument" in
    --public-cursor) public_cursor=1 ;;
    --personal-cursor) use_personal_cursor=1 ;;
    *) release_args+=("$argument") ;;
  esac
done
for argument in "${release_args[@]}"; do
  if [[ "$argument" == --help || "$argument" == -h ]]; then
    printf 'WSL cursor options\n  --public-cursor    Use official OoonanaTailless (default)\n  --personal-cursor  Use local personal cursor\n\n'
    exec bash "$SCRIPT_DIR/rebuild-full-i3-release.sh" "${release_args[@]}"
  fi
done

check_storage_root
if [[ "$public_cursor" -eq 1 || ( "$use_personal_cursor" -eq 0 && -z "${OOONANA_PERSONAL_CURSOR_DIR:-}" ) ]]; then
  unset OOONANA_PERSONAL_CURSOR_DIR OOONANA_PERSONAL_CURSOR_SIZE
  printf '[cursor] official OoonanaTailless cursor\n'
else
  personal_cursor="${OOONANA_PERSONAL_CURSOR_DIR:-$OOONANA_STORAGE_ROOT/build/personal-cursor/WindowsCursorConceptPersonal}"
  [[ -s "$personal_cursor/index.theme" && -s "$personal_cursor/cursors/left_ptr" ]] || {
    printf 'run-iso-build-wsl: incomplete personal cursor theme\n' >&2
    exit 1
  }
  export OOONANA_PERSONAL_CURSOR_DIR="$personal_cursor"
  if [[ -z "${OOONANA_PERSONAL_CURSOR_SIZE:-}" && -f "$personal_cursor/cursor-size" ]]; then
    IFS= read -r OOONANA_PERSONAL_CURSOR_SIZE <"$personal_cursor/cursor-size" || true
  fi
  export OOONANA_PERSONAL_CURSOR_SIZE="${OOONANA_PERSONAL_CURSOR_SIZE:-32}"
  printf '[cursor] optional personal cursor included; resulting ISO is for personal use only\n'
fi

exec bash "$SCRIPT_DIR/with-f-build-storage.sh" \
  bash "$SCRIPT_DIR/rebuild-full-i3-release.sh" "${release_args[@]}"
