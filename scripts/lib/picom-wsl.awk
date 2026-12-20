# Xephyr needs full repaint and continuous redirection.
BEGIN { print "# Ooonana WSL compositor adapter." }
# The nested display handles presentation. Waiting for vblank in Picom
# can spin indefinitely after a Xephyr mode change. Keep full repaints.
/^[[:space:]]*vsync[[:space:]]*=[[:space:]]*(true|false);[[:space:]]*$/ {
    print "vsync = false;"
    next
}
/^[[:space:]]*use-damage[[:space:]]*=[[:space:]]*(true|false);[[:space:]]*$/ {
    print "use-damage = false;"
    damage++
    next
}
/^[[:space:]]*unredir-if-possible[[:space:]]*=[[:space:]]*(true|false);[[:space:]]*$/ {
    print "unredir-if-possible = false;"
    redirect++
    next
}
{ print }
END { if (damage != 1 || redirect != 1) exit 1 }
