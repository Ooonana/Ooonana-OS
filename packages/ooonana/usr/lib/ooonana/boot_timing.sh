# Boot timestamps use kernel uptime.
record_boot_stage() {
  local uptime idle
  read -r uptime idle </proc/uptime || return 0
  case "$uptime" in ''|*[!0-9.]*) return 0 ;; esac
  { printf '%s\t%s\n' "$1" "$uptime" >>/run/ooonana/boot-timing.tsv; } 2>/dev/null || true
}

time_boot_step() {
  local stage="$1" status=0
  shift
  record_boot_stage "$stage-start"
  "$@" || status=$?
  record_boot_stage "$stage-end"
  return "$status"
}
