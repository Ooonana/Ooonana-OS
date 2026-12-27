# Desktop appearance and controls

Choose **Settings → Appearance** and select the surface treatment you prefer.
Check new windows and an open dialog after changing it. A custom app palette
or terminal color profile can override system colors.

| Theme | What to expect |
| --- | --- |
| Clear Glass | The Glass option uses translucent surfaces, visible edges and compositor blur where available. Check contrast over a bright background. |
| Graphite | Opaque dark surfaces with amber focus and selection marks. |
| Paper | Light surfaces with dark text, legible borders and matching window frames. |

Fresh desktops use Glass. The official cursor is `OoonanaTailless`. Files can
set the desktop and lock-screen backgrounds separately. In the lock view,
press Enter to reveal the password field. Press Enter again to authenticate.
The dock groups windows by app. Use the window list to restore a particular
session. The top panel carries services, media and system controls.

## Review a change

Check all three themes at normal and enlarged text sizes. Test both a narrow
display and a bright wallpaper. Inspect keyboard focus, disabled controls,
menu bounds and dialog contrast. Verify the [Qt palette bridge](../packages/qt-portal/README.md)
without overwriting app-specific profiles. Record physical display results in
the [hardware checklist](hardware-regression-checklist.md).

## Layout rules

- Opaque Graphite and Paper surfaces, amber interaction accents, existing
  mascot/app artwork, restrained rounding and compact normal text.
- Top panel carries system/service status; the flat dock carries application
  sessions. Full applications keep proper window management.
- Brand opens Applications below the panel at the left. Dock/keyboard launcher
  sits above the dock. System flyouts sit beneath Ooonana's top-right controls,
  on the display being used, with monitor and dock clearance.
- Quick controls follow one linear path: sound, compact connection rows,
  backlight, then supporting Settings/notifications/power actions. No borrowed
  quick-settings tile grid, Start-menu columns or calendar composition.
- Notifications prioritize the message stream and privacy/DND controls.
  Empty flyouts fit their content. Flyouts toggle/dismiss naturally and create
  no separate dock task.
- Let content and accessibility scaling determine size. Keep labels, control
  marks and their targets proportionate; do not enlarge containers by habit.
- Preserve native focus, authentication, Escape, clipboard/IME and reduced
  motion. Review normal and enlarged text in all three themes with actual GTK/i3.
