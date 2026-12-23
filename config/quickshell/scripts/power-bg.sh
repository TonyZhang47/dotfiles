#!/usr/bin/env bash
# Soft, dimmed copy of the current wallpaper for the power screen.
set -u
STATE="$HOME/.config/wallpapers/.current"
COLORS="$HOME/.config/quickshell/colors.scss"
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/rice"
STAMP="$CACHE/power-bg.stamp"
BLUR=10
mkdir -p "$CACHE"

src=""
if [ -f "$STATE" ]; then
    src=$(head -n 1 "$STATE")
fi
if [ -z "$src" ] || [ ! -f "$src" ]; then
    src="$HOME/.config/wallpapers/Anime/7.jpg"
fi
if [ ! -f "$src" ]; then
    src=$(find "$HOME/.config/wallpapers" -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) ! -name 'preview-*' ! -name '.*' 2>/dev/null | head -n 1)
fi
[ -n "$src" ] && [ -f "$src" ] || exit 1

bg=$(sed -n 's/^\$background: *\(#[0-9A-Fa-f][0-9A-Fa-f]*\).*/\1/p' "$COLORS" | head -n 1)
if [ -z "$bg" ]; then
    bg=$(sed -n 's/^RICE_BG=//p' "$HOME/.config/rice/colors.env" 2>/dev/null | head -n 1)
fi
[ -n "$bg" ] || bg="#272736"
key="$(stat -c '%Y-%s' "$src") $bg blur-$BLUR 1920x1200"
id=$(printf '%s' "$key" | cksum | awk '{print $1}')
OUT="$CACHE/power-bg-${id}.png"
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
    -resize '1920x1200^' -gravity center -extent 1920x1200 \
    -blur "0x${BLUR}" \
    -fill "$bg" -colorize 34% \
    -depth 8 "$tmp" || {
    printf '%s\n' "$src"
    exit 0
}
mv -f "$tmp" "$OUT"
find "$CACHE" -maxdepth 1 -name 'power-bg-*.png' ! -name "$(basename "$OUT")" -delete
printf '%s\n' "$key" >"$STAMP"
printf '%s\n' "$OUT"
