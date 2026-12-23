#!/usr/bin/env bash
# Super+D: flip the desktop between a light and a dark wallpaper palette.
MODE_FILE="$HOME/.config/rice/color-mode"
LOCK="${XDG_RUNTIME_DIR:-/tmp}/color-scheme.lock"
export PATH="$HOME/.local/bin:$PATH"

mkdir -p "$HOME/.config/rice"
exec 9>"$LOCK"
flock 9

current=$(tr -d '[:space:]' <"$MODE_FILE" 2>/dev/null || true)
if [ "$current" = light ]; then
    want=dark
    label=Dark
else
    want=light
    label=Light
fi
printf '%s\n' "$want" >"$MODE_FILE"

wallpaper=""
if [ -f "$HOME/.config/wallpapers/.current" ]; then
    wallpaper=$(head -n 1 "$HOME/.config/wallpapers/.current")
fi
if [ -z "$wallpaper" ] || [ ! -f "$wallpaper" ]; then
    printf '%s\n' "$current" >"$MODE_FILE"
    flock -u 9
    "$HOME/.config/quickshell/scripts/notify.sh" Theme "Theme" "No wallpaper to recolor"
    exit 1
fi

if ! "$HOME/.config/quickshell/scripts/update-color.sh" "$wallpaper" --quiet; then
    printf '%s\n' "${current:-dark}" >"$MODE_FILE"
    flock -u 9
    "$HOME/.config/quickshell/scripts/notify.sh" Theme "Theme" "Could not switch to $label"
    exit 1
fi

flock -u 9
"$HOME/.config/quickshell/scripts/notify.sh" Theme "Theme" "$label"
