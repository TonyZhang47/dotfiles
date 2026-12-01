#!/usr/bin/env bash
# Text for hyprlock labels. argv: day | time | cava | track
case "${1:-}" in
    day)
        # Wide-tracked weekday in the same light face as the lock clock.
        d=$(date +%A | tr '[:upper:]' '[:lower:]')
        d="$(printf '%s' "${d:0:1}" | tr '[:lower:]' '[:upper:]')${d:1}"
        printf '<span font_family="Iosevka Nerd Font Mono" font_weight="300" letter_spacing="11000">%s</span>\n' "$d"
        ;;
    time)
        date +"- %I:%M%p -"
        ;;
    cava)
        f="${XDG_RUNTIME_DIR:-/tmp}/hyprlock-cava"
        if [ -s "$f" ]; then
            cat "$f"
        else
            printf '▁%.0s' {1..42}
            printf '\n'
        fi
        ;;
    track)
        status=$(playerctl status 2>/dev/null || true)
        case "$status" in
            Playing|Paused) ;;
            *) printf '\n'; exit 0 ;;
        esac
        artist=$(playerctl metadata artist 2>/dev/null || true)
        title=$(playerctl metadata title 2>/dev/null || true)
        [ -n "$title" ] || { printf '\n'; exit 0; }
        STATUS="$status" ARTIST="$artist" TITLE="$title" python3 - <<'PY'
import html, os
def clip(text, limit=46):
    text = " ".join(text.split())
    if len(text) <= limit:
        return text
    return text[: limit - 1] + "…"
artist = clip(os.environ.get("ARTIST", ""))
title = clip(os.environ.get("TITLE", ""), 46 if not artist else 32)
line = f"{artist} — {title}" if artist else title
if os.environ.get("STATUS") == "Paused":
    line += "  (paused)"
print(html.escape(line))
PY
        ;;
esac
