#!/usr/bin/env bash
# Text for hyprlock labels. argv: day | time | cava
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
esac
