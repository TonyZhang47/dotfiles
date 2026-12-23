#!/bin/bash

STATE="$HOME/.config/wallpapers/.current"

pick_fallback() {
    local candidate
    for candidate in \
        "$HOME/.config/wallpapers/Anime/7.jpg" \
        "$HOME/.config/wallpapers/Landscapes/a0il9g1km4461.jpg"
    do
        if [ -f "$candidate" ]; then
            printf '%s\n' "$candidate"
            return 0
        fi
    done
    find "$HOME/.config/wallpapers" -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) \
        ! -name 'preview-*' ! -name '.*' 2>/dev/null | head -n 1
}

FALLBACK=$(pick_fallback)
WP="$FALLBACK"
SHOW="$WP"

if [ -f "$STATE" ]; then
    saved=$(head -n 1 "$STATE")
    if [ -n "$saved" ] && [ -f "$saved" ]; then
        WP="$saved"
    fi
fi

if [ -z "$WP" ] || [ ! -f "$WP" ]; then
    echo "No wallpaper found to restore" >&2
    exit 1
fi

if ! pgrep -x awww-daemon >/dev/null; then
    awww-daemon >/dev/null 2>&1 &
    sleep 0.4
fi

ext=$(echo "${WP##*.}" | tr 'A-Z' 'a-z')
case "$ext" in
    mp4|webm|mkv|mov)
        SHOW=$("$HOME/.config/quickshell/scripts/video-wallpaper.sh" poster "$WP" || true)
        [ -n "$SHOW" ] && [ -f "$SHOW" ] || SHOW="$FALLBACK"
        ;;
    *)
        "$HOME/.config/quickshell/scripts/video-wallpaper.sh" stop >/dev/null 2>&1 || true
        SHOW="$WP"
        ;;
esac

awww img "$SHOW" --resize crop >/dev/null 2>&1 || {
    sleep 0.5
    awww img "$SHOW" --resize crop >/dev/null 2>&1
}

case "$ext" in
    mp4|webm|mkv|mov)
        "$HOME/.config/quickshell/scripts/video-wallpaper.sh" start "$WP" >/dev/null 2>&1 || true
        ;;
esac

# The picture is back. Rebuild the palette from it so a reboot, a new
# terminal, and the lock screen all read the same colors.
"$HOME/.config/quickshell/scripts/update-color.sh" "$WP" --quiet >/dev/null 2>&1 || true
