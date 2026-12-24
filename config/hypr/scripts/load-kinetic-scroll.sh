#!/usr/bin/env bash
# Load the compositor kinetic-scroll plugin. Rebuild it when Hyprland's ABI changes.
set -euo pipefail

SRC="${HOME}/.local/src/hypr-kinetic-scroll"
DEST_DIR="${HOME}/.local/share/hyprland/plugins"
SO="${DEST_DIR}/hypr-kinetic-scroll.so"
STAMP="${DEST_DIR}/hypr-kinetic-scroll.abi"
ABI="$(hyprctl version | awk '/Version ABI string:/ { print $4 }')"

mkdir -p "$DEST_DIR"

need_build=0
if [[ ! -f "$SO" || ! -f "$STAMP" || "$(cat "$STAMP")" != "$ABI" ]]; then
    need_build=1
fi

if (( need_build )); then
    if [[ ! -d "$SRC" ]]; then
        git clone https://github.com/savonovv/hypr-kinetic-scroll.git "$SRC"
    fi
    make -C "$SRC" clean all
    cp -f "$SRC/hypr-kinetic-scroll.so" "$SO"
    printf '%s\n' "$ABI" > "$STAMP"
fi

if ! hyprctl plugin list | grep -q 'hypr-kinetic-scroll'; then
    hyprctl plugin load "$SO"
fi

# Config parse happens before the plugin exists, so apply the options now.
hyprctl eval 'hl.config({ plugin = { kinetic_scroll = { enabled = 1, decel = 0.92, min_velocity = 0.5, interval_ms = 8, delta_multiplier = 1.0, disable_in_browser = 1, stop_on_target_change = 1, disabled_classes = "kitty", debug = 0, stop_on_click = 0, stop_on_focus = 0 } } })'
