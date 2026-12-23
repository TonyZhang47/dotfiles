#!/usr/bin/env bash
# Build the GTK3 module that lets Nemo keep its window when the palette changes.
set -euo pipefail
SRC="$HOME/.config/rice/cssreload.c"
OUT_DIR="$HOME/.local/lib/gtk-3.0/modules"
OUT="$OUT_DIR/libcssreload.so"

[ -f "$SRC" ] || exit 0
command -v gcc >/dev/null 2>&1 || exit 0
pkg-config --exists gtk+-3.0 || exit 0

mkdir -p "$OUT_DIR"
if [ -f "$OUT" ] && [ "$OUT" -nt "$SRC" ]; then
    exit 0
fi
gcc -shared -fPIC -O2 -o "$OUT" "$SRC" $(pkg-config --cflags --libs gtk+-3.0)
