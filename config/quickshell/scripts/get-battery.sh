#!/usr/bin/env bash
# Prints capacity for the overlay meter.
# Refresh rate and the toast follow the mains plug, not battery charging.

BAT_PATH=(/sys/class/power_supply/BAT*)
if [ ! -e "${BAT_PATH[0]}" ]; then
    echo 0
    exit 0
fi

BAT=$(basename "${BAT_PATH[0]}")
cap=$(cat "/sys/class/power_supply/${BAT}/capacity")
echo "$cap"

online=""
found=0
for d in /sys/class/power_supply/*; do
    [ -r "$d/online" ] || continue
    t=$(cat "$d/type" 2>/dev/null || true)
    [ "$t" = "Mains" ] || continue
    found=1
    if [ "$(cat "$d/online" 2>/dev/null || true)" = 1 ]; then
        online=1
        break
    fi
    online=0
done
[ "$found" = 1 ] || exit 0

# One toast at 20%, one critical toast at 15%, until the charger is plugged in.
warn_low_battery() {
    local dir="${XDG_RUNTIME_DIR:-/tmp}"
    local f20="$dir/battery-warned-20"
    local f15="$dir/battery-warned-15"
    if [ "$online" != 0 ]; then
        rm -f "$f20" "$f15"
        return 0
    fi
    if [ "$cap" -le 15 ]; then
        if [ ! -f "$f15" ]; then
            notify-send -u critical -a Battery "Battery low" "${cap}% left"
            : >"$f15"
            : >"$f20"
        fi
    elif [ "$cap" -le 20 ]; then
        if [ ! -f "$f20" ]; then
            notify-send -a Battery "Battery low" "${cap}% left"
            : >"$f20"
        fi
        rm -f "$f15"
    else
        rm -f "$f20" "$f15"
    fi
}
warn_low_battery

panel_hz() {
    hyprctl monitors -j 2>/dev/null | python3 -c '
import json, sys
try:
    monitors = json.load(sys.stdin)
except Exception:
    raise SystemExit(0)
for monitor in monitors:
    if str(monitor.get("name") or "").startswith("eDP"):
        print(round(monitor.get("refreshRate") or 0))
        break
' 2>/dev/null || true
}

stamp="${XDG_RUNTIME_DIR:-/tmp}/battery-ac-online"
want=60
if [ "$online" = 1 ]; then
    want=$(awk '$1 == "monitor_rate" { gsub(/[",]/, "", $3); print $3; exit }' "$HOME/.config/hypr/settings.lua" 2>/dev/null || true)
    want=${want:-60}
fi
if [ ! -f "$stamp" ]; then
    printf '%s\n' "$online" >"$stamp"
    "$HOME/.config/quickshell/scripts/on-power-source.sh"
    exit 0
fi

prev=$(cat "$stamp" 2>/dev/null || echo "")
if [ "$prev" = "$online" ]; then
    [ "$(panel_hz)" = "$want" ] && exit 0
    POWER_HZ_ONLY=1 "$HOME/.config/quickshell/scripts/on-power-source.sh"
    exit 0
fi
printf '%s\n' "$online" >"$stamp"
"$HOME/.config/quickshell/scripts/on-power-source.sh"

if [ "$online" = 1 ]; then
    "$HOME/.config/quickshell/scripts/notify.sh" Battery "Plugged in" "${cap}%" >/dev/null 2>&1 &
else
    "$HOME/.config/quickshell/scripts/notify.sh" Battery "On battery" "${cap}%" >/dev/null 2>&1 &
fi
