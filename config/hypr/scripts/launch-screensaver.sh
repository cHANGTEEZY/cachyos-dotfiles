#!/usr/bin/env bash

set -u

runtime_dir="${XDG_RUNTIME_DIR:-/tmp}/changteezy-screensaver"
screensaver_class="org.changteezy.screensaver"
mode="${1:-lock}"

if pidof hyprlock >/dev/null 2>&1; then
    exit 0
fi

if pgrep -f "alacritty --class=$screensaver_class" >/dev/null 2>&1; then
    exit 0
fi

mkdir -p "$runtime_dir"
date +%s >"$runtime_dir/started-at"

# Ask the dock to drop its reserved strip before the window is placed.
# Otherwise Hyprland shifts the fullscreen terminal up by that height.
touch "$runtime_dir/cover"
for _ in $(seq 1 30); do
    hyprctl layers 2>/dev/null | grep -q 'quickshell-dock' || break
    sleep 0.05
done

launch_command="alacritty --class=$screensaver_class --config-file $HOME/.config/hypr/screensaver/alacritty.toml -e $HOME/.config/hypr/scripts/screensaver.sh"

# This setup uses Hyprland's Lua dispatchers; retain a standard-dispatcher
# fallback so the script also survives a future switch back to Hyprlang.
hyprctl dispatch "hl.dsp.exec_cmd([[$launch_command]])" >/dev/null 2>&1 ||
    hyprctl dispatch exec -- bash -lc "$launch_command"

# Seat the window on the full monitor, including the strip the dock reserved.
for _ in $(seq 1 40); do
    address=$(hyprctl clients -j | python3 -c '
import json, sys
for c in json.load(sys.stdin):
    if c.get("class") == "org.changteezy.screensaver":
        print(c.get("address") or "")
        break
')
    if [[ -n "$address" ]]; then
        hyprctl dispatch "hl.dsp.window.move({ window = \"address:$address\", x = 0, y = 0 })" >/dev/null 2>&1 || true
        break
    fi
    sleep 0.05
done

# Idle launches become a secure lock after 30 seconds. Preview has no timer.
if [[ "$mode" == "lock" ]]; then
    (
        sleep 30
        rm -f "$runtime_dir/timer.pid"

        if pgrep -f "alacritty --class=$screensaver_class" >/dev/null 2>&1; then
            loginctl lock-session
        fi
    ) &

    printf '%s\n' "$!" >"$runtime_dir/timer.pid"
fi
