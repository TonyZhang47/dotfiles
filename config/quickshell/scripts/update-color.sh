#!/bin/bash
export PATH="$HOME/.local/bin:$PATH"

run_if_exists() {
    if command -v "$1" >/dev/null 2>&1; then
        "$@"
    else
        echo "Skip: Command $1 not found."
    fi
}

SELECTED_WALLPAPER=$1
RELOAD_APPS=$2
# --quiet: rewrite every theme file without the fade or the toast.
# Used on login so a reboot comes back on the saved wallpaper's palette.
QUIET=0
if [[ "$RELOAD_APPS" == "--quiet" || "$RELOAD_APPS" == "--reapply" ]]; then
    QUIET=1
fi
WP_PATH=$("$HOME/.config/quickshell/scripts/resolve-wallpaper.sh" "$SELECTED_WALLPAPER") || {
    echo "Error: Wallpaper not found: $SELECTED_WALLPAPER"
    exit 1
}

NOTIFY_NAME="${SELECTED_WALLPAPER#live:}"
NOTIFY_NAME="${NOTIFY_NAME#static:}"

still_for() {
    local src="$1" ext stem preview dest
    ext=$(echo "${src##*.}" | tr 'A-Z' 'a-z')
    case "$ext" in
        gif|mp4|webm|mkv|mov) ;;
        *)
            printf '%s\n' "$src"
            return 0
            ;;
    esac
    stem=$(basename "$src")
    stem="${stem%.*}"
    preview="$(dirname "$src")/preview-${stem}.jpg"
    if [ -f "$preview" ]; then
        printf '%s\n' "$preview"
        return 0
    fi
    dest="$HOME/.cache/matugen/live-frames/${stem}.jpg"
    mkdir -p "$(dirname "$dest")"
    if [ "$ext" = gif ]; then
        if command -v magick >/dev/null 2>&1 && magick "${src}[0]" "$dest" 2>/dev/null; then
            printf '%s\n' "$dest"
            return 0
        fi
    elif command -v ffmpeg >/dev/null 2>&1 && ffmpeg -nostdin -loglevel error -y -ss 1 -i "$src" -frames:v 1 -q:v 2 "$dest" >/dev/null 2>&1 && [ -s "$dest" ]; then
        printf '%s\n' "$dest"
        return 0
    fi
    printf '%s\n' "$src"
}
STILL=$(still_for "$WP_PATH")

if [ "$QUIET" -eq 0 ]; then
    # The saved transition (circle, wipe, wave, random, ...) plays here.
    # Colors are generated after it so the fade does not drop frames.
    "$HOME/.config/hypr/scripts/wallpaper-transition.sh" "$WP_PATH" || true
fi
printf '%s\n' "$WP_PATH" > "$HOME/.config/wallpapers/.current"

LOCK_CONFIG="$HOME/.config/hypr/hyprlock.conf"
if [ -f "$LOCK_CONFIG" ]; then
    sed -i "s|^    path = .*|    path = $STILL|" "$LOCK_CONFIG"
fi

# a symlink here would let matugen overwrite the system theme
for css in "$HOME/.config/gtk-3.0/gtk.css" "$HOME/.config/gtk-4.0/gtk.css"; do
    if [ -L "$css" ]; then
        rm -f "$css"
    fi
done
mkdir -p \
    "$HOME/.cache/matugen" \
    "$HOME/.config/rice" \
    "$HOME/.config/gtk-3.0" \
    "$HOME/.config/gtk-4.0" \
    "$HOME/.config/qt5ct/colors" \
    "$HOME/.config/qt6ct/colors" \
    "$HOME/.config/btop/themes" \
    "$HOME/.config/heroic/themes" \
    "$HOME/.config/mpv"
SCHEME="$HOME/.config/rice/scheme.json"
MODE_FILE="$HOME/.config/rice/color-mode"
MODE=$(tr -d '[:space:]' <"$MODE_FILE" 2>/dev/null || true)
if [ "$MODE" != light ]; then
    MODE=dark
fi
if ! command -v matugen >/dev/null 2>&1; then
    echo "Skip: Command matugen not found."
else
    # Dry-run so the contrast pass can lift text before any theme file is written.
    matugen image --dry-run -q -j hex -m "$MODE" --source-color-index 0 "$STILL" > "$SCHEME"
    python3 "$HOME/.config/quickshell/scripts/ensure-contrast.py" "$SCHEME" || exit 1
    matugen json -q -m "$MODE" "$SCHEME"
fi

# File rewrites (lock screen, shell, editor, Firefox, GTK) always run.
# --generate-only skips poking apps that are already open.
if [[ "$RELOAD_APPS" != "--generate-only" && "$RELOAD_APPS" != "-g" ]]; then
    if command -v makoctl >/dev/null 2>&1; then
        makoctl reload >/dev/null 2>&1 || true
    fi

    if [ "$QUIET" -eq 0 ]; then
        "$HOME/.config/quickshell/scripts/notify.sh" Wallpaper "Wallpaper" "$NOTIFY_NAME" "$STILL"
    fi
fi

# listen_on is unix:/tmp/kitty. Older windows also use /tmp/kitty-<pid>.
if [[ "$RELOAD_APPS" != "--generate-only" && "$RELOAD_APPS" != "-g" ]]; then
    for SOCKET in /tmp/kitty /tmp/kitty-*; do
        if [ -S "$SOCKET" ]; then
            run_if_exists kitty @ --to "unix:$SOCKET" set-colors -a -c ~/.config/kitty/kitty-colors.conf
        fi
    done

    for sock in /tmp/nvim*; do
        if [ -S "$sock" ]; then
            run_if_exists nvim --server "$sock" --remote-send "<cmd>colorscheme lush-colors<CR>"
        fi
    done
fi

"$HOME/.config/quickshell/scripts/apply-app-theme.sh" || true
