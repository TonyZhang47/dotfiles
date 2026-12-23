#!/usr/bin/env bash
# Capture after the selection overlay is gone so slurp never tints the image.
set -u
export PATH="$HOME/.local/bin:$PATH"
GRIM="$HOME/.local/bin/grim"
[ -x "$GRIM" ] || GRIM=$(command -v grim)
MODE="${1:-region}"
DEST="${2:-}"
CLIPBOARD="${3:-1}"

wait_selection_gone() {
    local i=0
    while [ "$i" -lt 25 ]; do
        if ! hyprctl layers 2>/dev/null | grep -q 'namespace: selection'; then
            return 0
        fi
        sleep 0.02
        i=$((i + 1))
    done
}

geom=""
case "$MODE" in
    region)
        geom=$(slurp -d) || exit 0
        ;;
    output)
        geom=$(hyprctl monitors -j | python3 -c '
import json,sys
mons=json.load(sys.stdin)
mon=next((m for m in mons if m.get("focused")), mons[0])
scale=mon.get("scale") or 1
w=round(mon["width"]/scale)
h=round(mon["height"]/scale)
print("%s,%s %sx%s" % (mon.get("x",0), mon.get("y",0), w, h))
')
        ;;
    *)
        echo "usage: screenshot-capture.sh region|output [file] [clipboard 0|1]" >&2
        exit 1
        ;;
esac

[ -n "$geom" ] || exit 0
wait_selection_gone
sleep 0.04

if [ -n "$DEST" ]; then
    mkdir -p "$(dirname "$DEST")"
    "$GRIM" -g "$geom" "$DEST"
    if [ "$CLIPBOARD" = 1 ]; then
        wl-copy --type image/png < "$DEST"
    fi
else
    "$GRIM" -g "$geom" - | wl-copy --type image/png
fi
