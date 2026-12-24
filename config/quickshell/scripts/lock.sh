#!/usr/bin/env bash
# Lock from the power screen.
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

hyprlock -c "$HOME/.config/hypr/hyprlock.conf"
