#!/usr/bin/env bash
# Alt+S: drag a rectangle, read the text, copy it.
set -u

notify() {
    "$HOME/.config/ags/scripts/notify.sh" Text "$@"
}

missing=()
for cmd in slurp grim magick tesseract wl-copy; do
    command -v "$cmd" >/dev/null 2>&1 || missing+=("$cmd")
done
if [ ${#missing[@]} -gt 0 ]; then
    notify "Text copy unavailable" "Missing: ${missing[*]}"
    exit 1
fi

region=$(slurp -b "#00000080" -c "#888888ff" -w 1) || exit 0
[ -n "$region" ] || exit 0

text=$(grim -g "$region" - | magick - -colorspace Gray -normalize -contrast-stretch 2% -sharpen 0x1.0 -resize 200% png:- | tesseract - stdout -l eng --psm 6 2>/dev/null) || {
    notify "Text copy failed" "Could not read that area"
    exit 1
}

text=$(printf '%s' "$text" | sed -e 's/[[:space:]]*$//' -e '/./,$!d')
if [ -z "$text" ]; then
    notify "No text found" "Try a tighter box around the words"
    exit 0
fi

printf '%s' "$text" | wl-copy
preview=$(printf '%s' "$text" | tr '\n' ' ' | cut -c1-80)
notify "Copied text" "$preview"
