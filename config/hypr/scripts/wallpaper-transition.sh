#!/usr/bin/env bash
# Show an image with the transition saved in settings.lua.
#   wallpaper-transition.sh /path/to/image
# Videos play through mpvpaper. awww first shows a still of the video.
set -u
IMAGE="${1:?image}"
SETTINGS="$HOME/.config/hypr/settings.lua"
VIDEO="$HOME/.config/quickshell/scripts/video-wallpaper.sh"

if ! pgrep -x awww-daemon >/dev/null && ! pgrep -x awww >/dev/null; then
    awww-daemon >/dev/null 2>&1 &
    sleep 0.3
fi

ext=$(echo "${IMAGE##*.}" | tr 'A-Z' 'a-z')
SHOW="$IMAGE"
case "$ext" in
    mp4|webm|mkv|mov)
        SHOW=$("$VIDEO" poster "$IMAGE") || SHOW="$IMAGE"
        ;;
esac

read -r KIND DURATION <<EOF
$(awk '
    $1 == "wallpaper_transition" { gsub(/[",]/, "", $3); kind = $3 }
    $1 == "wallpaper_duration" { gsub(/,/, "", $3); dur = $3 }
    END {
        if (kind == "") kind = "random"
        if (dur == "") dur = "1.8"
        printf "%s %s\n", kind, dur
    }
' "$SETTINGS" 2>/dev/null || printf 'random 1.8\n')
EOF

case "$KIND" in
    fade|grow|outer|center|wipe|wave|slide|random) ;;
    *) KIND="random" ;;
esac

pick() {
    local items=("$@")
    printf '%s\n' "${items[RANDOM % ${#items[@]}]}"
}

TYPE="$KIND"
case "$KIND" in
    random) TYPE=$(pick fade left right top bottom wipe wave grow outer) ;;
    slide) TYPE=$(pick left right top bottom) ;;
esac

ARGS=(
    img "$SHOW"
    --resize crop
    --filter Lanczos3
    --transition-type "$TYPE"
    --transition-duration "$DURATION"
    --transition-fps 120
    --transition-bezier 0.42,0,0.58,1
)

case "$TYPE" in
    wipe|wave)
        ARGS+=(--transition-angle "$((RANDOM % 360))")
        ;;
    grow|outer)
        POS=$(python3 - "$HOME" <<'PY'
import json, subprocess, sys
try:
    raw = subprocess.check_output(["hyprctl", "cursorpos"], text=True).strip().replace(" ", "")
    x_str, y_str = raw.split(",", 1)
    x, y = int(x_str), int(y_str)
except Exception:
    raise SystemExit
try:
    monitors = json.loads(subprocess.check_output(["hyprctl", "monitors", "-j"], text=True))
except Exception:
    print(f"{x},{y}")
    raise SystemExit
for monitor in monitors:
    left, top = int(monitor.get("x", 0)), int(monitor.get("y", 0))
    width, height = int(monitor.get("width", 0)), int(monitor.get("height", 0))
    if left <= x < left + width and top <= y < top + height:
        print(f"{x - left},{y - top}")
        raise SystemExit
print(f"{x},{y}")
PY
)
        if [ -n "${POS:-}" ]; then
            ARGS+=(--transition-pos "$POS" --invert-y)
        fi
        ;;
esac

awww "${ARGS[@]}"

case "$ext" in
    mp4|webm|mkv|mov)
        "$VIDEO" start "$IMAGE" >/dev/null 2>&1 || true
        ;;
    *)
        "$VIDEO" stop >/dev/null 2>&1 || true
        ;;
esac
