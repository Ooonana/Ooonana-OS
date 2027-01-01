# shellcheck shell=sh
# Ooonana shell helpers.

export PATH="/sbin:/bin:/usr/sbin:/usr/bin${PATH:+:$PATH}"

# BusyBox can give the live root console HOME=/. Keep X cookies in /root
# and use the normal user session if someone types just "startx".
if [ -z "${DISPLAY:-}" ] && [ "$(id -u)" = 0 ] &&
  [ -x /usr/bin/ooonana-i3-session ] &&
  grep -Eq '(^| )ooonana\.live=1( |$)' /proc/cmdline 2>/dev/null &&
  ! grep -Eq '(^| )ooonana\.install=1( |$)' /proc/cmdline 2>/dev/null; then
  case "${HOME:-}" in ""|/) export HOME=/root ;; esac
  if [ -z "${XINITRC:-}" ] && [ ! -f "$HOME/.xinitrc" ]; then
    export XINITRC=/usr/bin/ooonana-i3-session
  fi
fi

bunana() {
  if [ "$#" -eq 0 ]; then
    printf 'Leaving this shell. For power off use bunana --shutdown. For reboot use bunana --restart.\n'
    exit 0
  fi
  /usr/bin/bunana "$@"
}
