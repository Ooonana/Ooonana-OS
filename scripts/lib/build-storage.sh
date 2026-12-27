#!/usr/bin/env bash
# One root for generated artifacts. The checkout is always resolved separately.
export OOONANA_STORAGE_ROOT="${OOONANA_STORAGE_ROOT:-/mnt/c/Ooonana/ooonana-os}"

check_storage_root() {
  local root="$OOONANA_STORAGE_ROOT"
  [[ "$root" == /*/* && "$root" != */ && "$root" != *$'\n'* &&
     "$(realpath -m -- "$root")" == "$root" ]] || {
    echo 'Unsafe storage root: use an absolute, canonical path without links' >&2
    return 1
  }
  if [[ "$root" == /mnt/* ]]; then
    [[ "$root" == /mnt/c/* && -d "$root" ]] && check_c_backing "$root" || {
      echo 'Windows build storage must be an existing directory on C: DrvFS' >&2
      return 1
    }
  fi
}

check_c_backing() {
  local drive
  drive="$(findmnt -n -o SOURCE --target "$1")" || return 1
  [[ "${drive%\\}" == C: && "$(findmnt -n -o FSTYPE --target "$1")" == 9p ]]
}

# Match a single owned directory, never a nested path hidden inside a glob.
check_build_workspace() {
  local path="$1" parent="$OOONANA_STORAGE_ROOT/$2" prefix="$3"
  check_storage_root || return 1
  [[ "${path%/*}" == "$parent" && "${path##*/}" == "$prefix"?* &&
     -d "$path" && "$(realpath -e -- "$path")" == "$path" ]]
}

check_native_cache() {
  [[ "$1" == */build-root.ext4 && -f "$1" && ! -L "$1" ]] &&
    check_build_workspace "${1%/*}" qa qa-i3-controls-
}
