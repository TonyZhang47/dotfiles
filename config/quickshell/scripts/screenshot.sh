#!/bin/bash
# Same capture path as Super+S, so region shots never include the selection overlay.

CAP="$HOME/.config/quickshell/scripts/screenshot-capture.sh"
CHOICE=$(printf "Fullscreen\nRegion\nClipboard (Region)" | rofi -dmenu -p "∂")
mkdir -p "$HOME/Pictures/Screenshots"
STAMP=$(date +%Y-%m-%d-%H%M%S)

case "$CHOICE" in
  "Fullscreen")
    "$CAP" output "$HOME/Pictures/Screenshots/${STAMP}_shot.png" 1
    ;;
  "Region")
    "$CAP" region "$HOME/Pictures/Screenshots/${STAMP}_shot.png" 1
    ;;
  "Clipboard (Region)")
    "$CAP" region "" 1
    ;;
  *)
    exit 0
    ;;
esac
