#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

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

assert_png() {
  local path="$1"
  [[ -f "$path" ]] || fail "missing PNG: $path"
  magic="$(xxd -p -l 8 "$path")"
  [[ "$magic" == "89504e470d0a1a0a" ]] || fail "bad PNG magic: $path"
}

logo_svg="$ROOT/branding/logo.svg"
wallpaper_svg="$ROOT/branding/wallpaper.svg"
i3_config="$ROOT/branding/i3/config"
grub_logo="$ROOT/packages/ooonana/usr/share/ooonana/grub-logo.txt"

[[ -f "$logo_svg" ]] || fail "missing logo.svg"
[[ -f "$wallpaper_svg" ]] || fail "missing wallpaper.svg"
[[ -f "$i3_config" ]] || fail "missing i3 config"
[[ -f "$grub_logo" ]] || fail "missing GRUB logo"
assert_png "$ROOT/branding/logo.png"
assert_png "$ROOT/branding/boot-mark.png"
assert_contains "$(<"$ROOT/branding/boot-mark.svg")" 'viewBox="0 0 256 176"'
assert_png "$ROOT/branding/wallpaper.png"
assert_png "$ROOT/branding/desktop-0.9.png"

logo="$(<"$logo_svg")"
wallpaper="$(<"$wallpaper_svg")"
desktop_wallpaper="$(<"$ROOT/branding/desktop-0.9.svg")"
config="$(<"$i3_config")"
grub="$(<"$grub_logo")"
readme_grub="$(awk '/^```$/ { if (inside) exit; inside=1; next } inside { print }' "$ROOT/README.md")"

assert_contains "$logo" "<svg"
assert_contains "$logo" "Ooonana OS"
assert_contains "$logo" "ooonana-face"
assert_contains "$logo" "ooonana-ascii"
assert_contains "$logo" "#ffb21a"
assert_contains "$logo" '      __________________'
assert_contains "$logo" '  /  |     \______/     | \'
assert_contains "$grub" '      __________________'
assert_contains "$grub" '  /  |     \______/     | \'
[[ "$grub" == "$readme_grub" ]] || fail "GRUB logo must exactly match README logo"
[[ "$logo" != *'<path'* ]] || fail "logo must be ASCII rendered, not vector face"
assert_contains "$wallpaper" 'viewBox="0 0 1920 1080"'
assert_contains "$wallpaper" "Ooonana OS"
assert_contains "$wallpaper" "ooonana-wallpaper"
assert_contains "$wallpaper" 'id="ooonana-horizon"'
assert_contains "$wallpaper" 'id="ooonana-panel-grid"'
assert_contains "$wallpaper" '>Ooonana<'
assert_contains "$wallpaper" "ooonana-ascii"
assert_contains "$wallpaper" "Default dark mode"
assert_contains "$wallpaper" "black background / orange cursor"
assert_contains "$wallpaper" "#ffb21a"
assert_contains "$wallpaper" '      __________________'
assert_contains "$wallpaper" '  /  |     \______/     | \'
assert_contains "$desktop_wallpaper" 'viewBox="0 0 1920 1080"'
assert_contains "$desktop_wallpaper" 'fill="#101317"'
assert_contains "$desktop_wallpaper" 'stroke="#ffb21a"'
assert_not_contains "$desktop_wallpaper" 'opacity='
assert_contains "$config" '# i3 config file (v4)'
assert_contains "$config" 'set $mod Mod4'
assert_contains "$config" 'bindsym $mod+Return exec ooonana-theme-env xterm'
assert_contains "$config" 'floating_modifier $mod'
assert_not_contains "$config" 'bindsym --whole-window $mod+button1 move'
assert_not_contains "$config" 'bindsym --whole-window $mod+button3 resize'
for workspace in {1..10}; do
  key="$((workspace % 10))"
  assert_contains "$config" "bindsym \$mod+$key workspace number $workspace"
  assert_contains "$config" "bindsym \$mod+Shift+$key move container to workspace number $workspace"
done
assert_contains "$config" 'bindsym $mod+Control+Left workspace prev'
assert_contains "$config" 'bindsym $mod+Control+Right workspace next'
assert_contains "$config" 'exec_always --no-startup-id ooonana-panel-start'
panel_start="$(<"$ROOT/packages/ooonana/usr/bin/ooonana-panel-start")"
assert_contains "$panel_start" 'exec python3 /usr/lib/ooonana/panel_session.py'
assert_not_contains "$panel_start" 'killall'
panel_session="$(<"$ROOT/packages/ooonana/usr/lib/ooonana/panel_session.py")"
assert_contains "$panel_session" '["polybar", "-c", "/etc/ooonana/polybar.ini", "ooonana"]'
assert_contains "$panel_session" '"ooonana-dock"]'
assert_contains "$panel_session" 'fcntl.flock'
assert_contains "$config" 'bindsym Control+Shift+Escape exec ooonana-processes'
assert_contains "$config" 'rofi -show drun -theme /etc/ooonana/rofi.rasi'
assert_contains "$config" 'glass_blur.py native) || cfg=/etc/ooonana/picom.conf'
assert_contains "$config" 'picom --backend glx --config "$cfg"'
assert_contains "$config" 'picom --backend xrender --config "$cfg"'
assert_contains "$config" 'dunst -config /etc/ooonana/dunstrc'
assert_contains "$config" 'exec_always --no-startup-id ooonana-xsettings'
assert_contains "$config" 'hide_edge_borders none'
assert_contains "$config" 'default_border normal 1'
assert_contains "$config" 'default_floating_border normal 1'
assert_contains "$config" 'class="^OoonanaApp$"'
assert_contains "$config" 'class="^OoonanaSpotlight$"'
assert_contains "$config" 'bindsym $mod+r fullscreen disable, mode "resize"'
assert_contains "$config" 'bindsym $mod+m fullscreen disable, move scratchpad'
assert_contains "$config" 'bindsym $mod+Shift+f exec ooonana-files'
assert_contains "$config" 'bindsym $mod+Shift+w exec ooonana-browser'
assert_contains "$config" 'bindsym $mod+Shift+a exec ooonana-ai-launch'
assert_contains "$config" 'bindsym $mod+Shift+o exec ooonana-packages-app'
assert_contains "$config" 'bindsym $mod+n exec ooonana-wifi'
assert_contains "$config" 'bindsym $mod+b exec ooonana-bluetooth'
assert_contains "$config" 'bindsym $mod+Shift+b exec ooonana-rofi-bluetooth'
assert_contains "$config" 'bindsym $mod+Shift+n exec ooonana-rofi-wifi'
assert_contains "$config" 'bindsym $mod+Shift+p exec ooonana-wallpaper'
assert_contains "$config" 'bindsym Print exec ooonana-screenshot'
assert_contains "$config" 'bindsym $mod+Shift+g exec ooonana-editor'
assert_contains "$config" 'bindsym $mod+Shift+m exec ooonana-music'
assert_contains "$config" 'bindsym $mod+Shift+x exec ooonana-processes'
assert_contains "$config" 'bindsym $mod+Shift+u exec ooonana-ranger'
assert_contains "$config" 'bindsym $mod+Shift+t exec ooonana-theme-env toggle'
assert_contains "$config" 'bindsym XF86TouchpadToggle exec ooonana-touchpad toggle'
assert_contains "$config" 'bindsym XF86TouchpadOn exec ooonana-touchpad on'
assert_contains "$config" 'bindsym XF86TouchpadOff exec ooonana-touchpad off'
assert_contains "$config" 'exec_always --no-startup-id ooonana-theme-env apply'

printf 'ok branding-assets\n'
