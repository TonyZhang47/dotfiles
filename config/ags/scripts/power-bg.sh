#!/usr/bin/env bash
# Blurred, dimmed copy of the current wallpaper for the power screen.
set -u
STATE="$HOME/.config/wallpapers/.current"
COLORS="$HOME/.config/ags/colors.scss"
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/rice"
OUT="$CACHE/power-bg.png"
STAMP="$CACHE/power-bg.stamp"
mkdir -p "$CACHE"

src=""
if [ -f "$STATE" ]; then
    src=$(head -n 1 "$STATE")
fi
if [ -z "$src" ] || [ ! -f "$src" ]; then
    src="$HOME/.config/wallpapers/7.jpg"
fi
[ -f "$src" ] || exit 1

bg=$(sed -n 's/^\$background: *\(#[0-9A-Fa-f][0-9A-Fa-f]*\).*/\1/p' "$COLORS" | head -n 1)
[ -n "$bg" ] || bg="#1c1b11"
key="$(stat -c '%Y-%s' "$src") $bg"
if [ -f "$OUT" ] && [ "$(cat "$STAMP" 2>/dev/null || true)" = "$key" ]; then
    printf '%s\n' "$OUT"
    exit 0
fi

frame="$src"
case "$src" in
    *.gif|*.GIF|*.mp4|*.mkv|*.webm|*.mov)
        frame="$CACHE/power-frame.png"
        ffmpeg -y -i "$src" -frames:v 1 "$frame" >/dev/null 2>&1 || exit 1
        ;;
esac

tmp="$CACHE/power-bg.next.png"
magick "$frame[0]" \
    -resize '1600x900^' -gravity center -extent 1600x900 \
    -blur 0x26 \
    -fill "$bg" -colorize 34% \
    -depth 8 "$tmp" || exit 1
mv -f "$tmp" "$OUT"
printf '%s\n' "$key" >"$STAMP"
printf '%s\n' "$OUT"
