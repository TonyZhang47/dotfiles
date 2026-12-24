#!/usr/bin/env bash
# Plugged in: saved refresh rate, idle lock off.
# Unplugged: 60 Hz on the internal panel when that rate is available, idle lock on.
# The plug decides this. Charging, full, and a charge cap do not.
set -u
FULL="$HOME/.config/hypr/hypridle.conf"
SLEEP="$HOME/.config/hypr/hypridle-sleep.conf"

# Returns 0 when a mains adapter is plugged in, 1 when every mains
# adapter is unplugged, and 2 when no mains adapter can be read.
plugged_in() {
    local d t online found=0
    for d in /sys/class/power_supply/*; do
        [ -r "$d/online" ] || continue
        t=$(cat "$d/type" 2>/dev/null || true)
        [ "$t" = "Mains" ] || continue
        online=$(cat "$d/online" 2>/dev/null || true)
        found=1
        [ "$online" = 1 ] && return 0
    done
    [ "$found" = 1 ] && return 1
    return 2
}

read_setting() {
    awk -v key="$1" '
        $1 == key {
            gsub(/[",]/, "", $3)
            print $3
            exit
        }
    ' "$HOME/.config/hypr/settings.lua" 2>/dev/null || true
}

panel_info() {
    hyprctl monitors -j 2>/dev/null | python3 -c '
import json, sys
try:
    monitors = json.load(sys.stdin)
except Exception:
    raise SystemExit(0)
panel = next((m for m in monitors if str(m.get("name") or "").startswith("eDP")), None)
if panel is None and monitors:
    panel = monitors[0]
if not panel:
    raise SystemExit(0)
name = panel.get("name") or ""
mode = ""
width = panel.get("width")
height = panel.get("height")
if width and height:
    mode = f"{int(width)}x{int(height)}"
scale = panel.get("scale") or 1
rate = round(panel.get("refreshRate") or 0)
print(f"{name}\t{mode}\t{scale}\t{rate}")
' 2>/dev/null || true
}

set_panel_hz() {
    local want="$1"
    local info name mode scale cur
    info=$(panel_info)
    [ -n "$info" ] || return 0
    IFS=$'\t' read -r name mode scale cur <<<"$info"
    [ -n "$name" ] || return 0
    mode=$(read_setting monitor_mode)
    scale=$(read_setting monitor_scale)
    if [ -z "$mode" ] || [ "$mode" = preferred ]; then
        mode=$(panel_info | awk -F '\t' '{print $2}')
    fi
    scale=${scale:-1}
    [ -n "$mode" ] || return 0
    [ "$cur" = "$want" ] && return 0
    hyprctl eval "hl.monitor({ output = \"${name}\", mode = \"${mode}@${want}\", position = \"auto\", scale = ${scale} })" >/dev/null 2>&1 || true
}

start_idle() {
    pkill -x hypridle >/dev/null 2>&1 || true
    sleep 0.2
    setsid -f hypridle -c "$1" >/dev/null 2>&1 || true
}

plugged_in
case $? in
    0) on_ac=1 ;;
    1) on_ac=0 ;;
    *) exit 0 ;;
esac

SAVED_RATE=$(read_setting monitor_rate)
SAVED_RATE=${SAVED_RATE:-60}

if [ "$on_ac" = 1 ]; then
    set_panel_hz "$SAVED_RATE"
    [ "${POWER_HZ_ONLY:-0}" = 1 ] && exit 0
    # Idle dim and lock stay off on AC. The sleep helper still locks the
    # screen when the lid closes and turns it back on after wake.
    start_idle "$SLEEP"
else
    set_panel_hz 60
    [ "${POWER_HZ_ONLY:-0}" = 1 ] && exit 0
    start_idle "$FULL"
fi

"$HOME/.config/quickshell/scripts/video-wallpaper.sh" sync-power >/dev/null 2>&1 || true
