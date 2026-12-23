#!/usr/bin/env bash
# Lock from the power screen. Start the lock-screen visualizer, then hyprlock.
export PATH="$HOME/.local/bin:$PATH"
pidof hyprlock >/dev/null && exit 0

# Always lock on the wallpaper that is on screen right now.
STATE="$HOME/.config/wallpapers/.current"
LOCK_CONFIG="$HOME/.config/hypr/hyprlock.conf"
if [ -f "$STATE" ] && [ -f "$LOCK_CONFIG" ]; then
    WP=$(head -n 1 "$STATE")
    if [ -n "$WP" ] && [ -f "$WP" ]; then
        STILL="$WP"
        case "${WP##*.}" in
            mp4|webm|mkv|mov|gif|MP4|WEBM|MKV|MOV|GIF)
                stem=$(basename "$WP")
                stem="${stem%.*}"
                preview="$(dirname "$WP")/preview-${stem}.jpg"
                [ -f "$preview" ] && STILL="$preview"
                ;;
        esac
        sed -i "s|^    path = .*|    path = $STILL|" "$LOCK_CONFIG"
    fi
fi

CAVA_PID=""
if command -v cava >/dev/null 2>&1; then
    mkdir -p "${XDG_RUNTIME_DIR:-/tmp}"
    setsid -f "$HOME/.config/hypr/scripts/lock-cava.sh" >/dev/null 2>&1 &
    CAVA_PID=$!
fi

cleanup() {
    if [ -n "$CAVA_PID" ]; then
        kill "$CAVA_PID" >/dev/null 2>&1 || true
        pkill -f '/hypr/scripts/lock-cava.sh' >/dev/null 2>&1 || true
        pkill -f 'cava -p .*/cava/hyprlock' >/dev/null 2>&1 || true
    fi
}
trap cleanup EXIT

hyprlock -c "$HOME/.config/hypr/hyprlock.conf"
