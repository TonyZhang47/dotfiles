#!/usr/bin/env bash
# one setcursor on startup races and leaves adwaita until something else recreates it
THEME="Bibata-Modern-Ice"
SIZE=$(awk -F= '/^[[:space:]]*cursor_size[[:space:]]*=/ { gsub(/[^0-9]/, "", $2); print $2; exit }' "$HOME/.config/hypr/settings.lua")
SIZE=${SIZE:-20}

gsettings set org.gnome.desktop.interface cursor-theme "$THEME" >/dev/null 2>&1 || true
gsettings set org.gnome.desktop.interface cursor-size "$SIZE" >/dev/null 2>&1 || true

for _ in 1 2 3 4 5 6 8 10 12; do
    if hyprctl setcursor "$THEME" "$SIZE" >/dev/null 2>&1; then
        exit 0
    fi
    sleep 0.4
done
exit 1
