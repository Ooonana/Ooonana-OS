#!/bin/sh
# WSL-local adaptation; never rewrites the packaged launcher or ISO payload.
set -eu
target_root="${OOONANA_ROOT:-/}"
target_root="$(readlink -f "$target_root")"
prefix="${target_root%/}"
[ "$(sed -n 's/^ID=//p' "$prefix/etc/os-release" | tr -d '\"')" = ooonana ] || {
  echo 'WSL adapter: refusing non-Ooonana root' >&2; exit 1;
}
[ -f "$prefix/etc/wsl.conf" ] || { echo 'WSL adapter: missing WSL configuration' >&2; exit 1; }
source_helper="$prefix/usr/bin/start-ooonana-i3"
[ -x "$source_helper" ] || { echo 'WSL adapter: missing packaged launcher' >&2; exit 1; }
mkdir -p "$prefix/usr/local/bin"
work="$(mktemp -d "$prefix/usr/local/bin/.ooonana-wsl-adapter.XXXXXX")"
trap 'rm -f -- "$work/launcher" "$work/picom" "$work/compositor.conf"; rmdir -- "$work"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
# Derive from installed version instead of maintaining a forked launcher.
runtime_library="$(dirname "$0")/lib/wsl-runtime.sh"
[ -f "$runtime_library" ] || { echo 'WSL adapter: runtime guards missing' >&2; exit 1; }
awk -v library="$runtime_library" '
  NR == 1 {
    print
    while ((getline line < library) > 0) { print line; library_lines++ }
    close(library)
    next
  }
  /\/usr\/bin\/start-ooonana-i3/ {
    calls += gsub(/\/usr\/bin\/start-ooonana-i3/, "/usr/local/bin/start-ooonana-i3")
  }
  /\[ "\$tries" -le 50 \]/ {
    waits += sub(/-le 50/, "-le 600")
  }
  /unknown desktop user/ {
    print
    print "    ooonana_wsl_prepare_runtime \"$(id -u \"$SESSION_USER\")\" \"$(id -g \"$SESSION_USER\")\" || return 1"
    prepare++; next
  }
  /stat -c %a \/tmp\/\.X11-unix/ && /!= 1777/ {
    print "    { [ \"$(stat -c %a /tmp/.X11-unix 2>/dev/null || true)\" != 1777 ] ||"
    print "      ! ooonana_wsl_runtime_ready \"$(id -u)\"; }; then"
    readiness++; next
  }
  /^  if \[ "\$\{OOONANA_WSL_SOCKET_READY:-0\}" = 1 \]; then$/ {
    print "  if is_wsl_session; then"
    select_runtime++; next
  }
  /XDG_RUNTIME_DIR=.*ooonana\/wsl-runtime/ {
    print "    ooonana_wsl_runtime_ready \"$(id -u)\" || { echo \"WSL runtime not prepared; relaunch through the WSL socket setup\" >&2; return 1; }"
    print "    if [ \"${XDG_RUNTIME_DIR:-}\" != \"/run/user/$(id -u)\" ]; then"
    print "      unset DBUS_SESSION_BUS_ADDRESS OOONANA_DBUS_SESSION"
    print "    fi"
    print "    XDG_RUNTIME_DIR=\"/run/user/$(id -u)\""
    if ((getline line) <= 0 || line !~ /mkdir -p "\$XDG_RUNTIME_DIR"/) exit 1
    if ((getline line) <= 0 || line !~ /chmod 0700 "\$XDG_RUNTIME_DIR"/) exit 1
    runtime++; next
  }
  { print }
  /^run_nested_i3\(\) \{$/ {
    print "  export GDK_BACKEND=x11 QT_QPA_PLATFORM=xcb"
    backends++
  }
  END { if (calls != 3 || waits != 1 || backends != 1 || !library_lines || prepare != 1 ||
            readiness != 1 || select_runtime != 1 || runtime != 1) exit 1 }
' "$source_helper" >"$work/launcher" || {
  echo 'WSL adapter: unknown launcher layout; existing override retained' >&2; exit 1;
}
sh -n "$work/launcher"
install -m 0755 "$work/launcher" "$prefix/usr/local/bin/start-ooonana-i3"
# Xephyr/WSLg can lose XDamage regions: Nemo's sidebar/menu remained black
# until full repaint. Keep this workaround outside packaged/physical defaults.
compositor="$prefix/usr/local/bin/picom"
wsl_config="$prefix/etc/ooonana/picom-wsl.conf"
cat >"$work/picom" <<'COMPOSITOR'
#!/bin/sh
# Ooonana WSL compositor adapter.
if [ "$#" -eq 4 ] && [ "$1" = --backend ] &&
   { [ "$2" = xrender ] || [ "$2" = glx ]; } &&
   [ "$3" = --config ] && [ "$4" = /etc/ooonana/picom.conf ]; then
  exec /usr/bin/picom --backend "$2" --config /etc/ooonana/picom-wsl.conf --no-use-damage
fi
# Preserve custom invocation/configuration rather than forcing desktop defaults.
exec /usr/bin/picom --no-use-damage "$@"
COMPOSITOR
sh -n "$work/picom"

file_digest() {
  checksum="$(sha256sum "$1")" || return 1
  printf '%s\n' "${checksum%% *}"
}

stock_wsl_policy() {
  if [ ! -e "$wsl_config" ]; then
    return 0
  fi
  generated_digest="$(file_digest "$work/compositor.conf")" || return 1
  # Earlier stock copies are recognized by their complete contents.
  case "$(file_digest "$wsl_config")" in
    "$generated_digest"|20ff16141b2aedea30ece1fceb054540d394397c58b2a4e98e61040e0b36e028|3e7cdda75f620c17217a9dc9f7d618e4e340f3c75306da64e8942c54786f2d6c|e2b0e8eab098497506299102e309a889d5f7faf8d9a109616e34a8a30739315c|eef3d0b55873d4a34b14795ebd363fcf952c0f12783d58774262ddd7720108a7|cf02dbb4418029f563fef2db2d07a5f4504e064412d391a74df3cd4ec66dbb60|a6bfc3b902bc073a65068d7fd99d885748f096c0e0066ffcf0fb4fe202189727)
      return 0 ;;
  esac
  return 1
}

wrapper_digest="$(file_digest "$work/picom")"
if [ -L "$compositor" ] || { [ -e "$compositor" ] &&
   { [ ! -f "$compositor" ] || [ "$(file_digest "$compositor")" != "$wrapper_digest" ]; }; }; then
  echo 'WSL compositor: custom local wrapper retained; full-repaint adaptation skipped' >&2
elif [ -L "$wsl_config" ] || { [ -e "$wsl_config" ] && [ ! -f "$wsl_config" ]; }; then
  echo 'WSL compositor: custom local config retained; adaptation skipped' >&2
else
  # Xephyr needs full redraw and continuous redirection.
  if ! awk -f "$(dirname "$0")/lib/picom-wsl.awk" "$prefix/etc/ooonana/picom.conf" >"$work/compositor.conf"; then
    echo 'WSL compositor: unknown config layout; existing override retained' >&2
    exit 1
  fi
  if stock_wsl_policy; then
    install -m 0644 "$work/compositor.conf" "$wsl_config"
    install -m 0755 "$work/picom" "$compositor"
  else
    echo 'WSL compositor: custom local config retained; adaptation skipped' >&2
  fi
fi
echo 'WSL desktop adapter installed: /usr/local/bin/start-ooonana-i3'
