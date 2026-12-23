#!/usr/bin/env bash
# Super+S copies a region. Super+Shift+S also saves it.
set -u
mkdir -p "$HOME/Pictures/Screenshots"
CAP="$HOME/.config/quickshell/scripts/screenshot-capture.sh"
case "${1:-clip}" in
    clip) exec "$CAP" region "" 1 ;;
    save) exec "$CAP" region "$HOME/Pictures/Screenshots/$(date +%Y-%m-%d-%H%M%S)_shot.png" 1 ;;
    *) exit 1 ;;
esac
