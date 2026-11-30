#!/bin/sh
# Lock the session with the Quickshell lock screen (Lock.qml), falling back
# to hyprlock if it fails to start or logs errors while coming up, so a
# broken lock screen can never leave the session unlocked or unusable.
QS_LOCK="$HOME/.config/quickshell/liquid-glass/Lock.qml"
LOG="${XDG_RUNTIME_DIR:-/tmp}/qs-lock.log"

# Already locked by us or by hyprlock.
pgrep -f "^(/usr/bin/)?qs .*Lock\.qml" >/dev/null && exit 0
pidof hyprlock >/dev/null && exit 0

qs --no-duplicate -p "$QS_LOCK" >"$LOG" 2>&1 &
pid=$!

fallback() {
    kill "$pid" 2>/dev/null
    exec hyprlock
}

# Wait for the config to load (up to 5 s).
i=0
while [ $i -lt 50 ]; do
    grep -q "Configuration Loaded" "$LOG" && break
    grep -q -i "Failed to load configuration" "$LOG" && fallback
    kill -0 "$pid" 2>/dev/null || fallback
    sleep 0.1
    i=$((i + 1))
done
[ $i -ge 50 ] && fallback

# Then give the lock surfaces a moment, and bail out on any QML error.
sleep 1.2
grep -q -E "ERROR|TypeError|ReferenceError|is not a type|unavailable" "$LOG" && fallback
kill -0 "$pid" 2>/dev/null || fallback
exit 0
