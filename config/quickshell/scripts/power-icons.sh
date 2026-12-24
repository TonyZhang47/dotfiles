#!/usr/bin/env bash
# Recolor the power-screen symbolic icons to the current theme foreground.
# Keep them as SVG so Qt can rasterize at the screen pixel size.
set -u
COLORS="$HOME/.config/quickshell/colors.scss"
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/rice/power-icons"
mkdir -p "$CACHE"

fg=$(sed -n 's/^\$foreground: *\(#[0-9A-Fa-f][0-9A-Fa-f]*\).*/\1/p' "$COLORS" | head -n 1)
[ -n "$fg" ] || fg="#c0ada1"

find_icon() {
    local name="$1" candidate
    for candidate in \
        "/usr/share/icons/Adwaita/symbolic/actions/${name}.svg" \
        "/usr/share/icons/Adwaita/symbolic/status/${name}.svg" \
        "/usr/share/icons/breeze-dark/actions/22/${name}.svg" \
        "/usr/share/icons/breeze/actions/22/${name}.svg"
    do
        if [ -f "$candidate" ]; then
            printf '%s\n' "$candidate"
            return 0
        fi
    done
    find /usr/share/icons -name "${name}.svg" 2>/dev/null | head -n 1
}

names=(system-shutdown-symbolic system-reboot-symbolic system-lock-screen-symbolic weather-clear-night-symbolic)
srcs=()
key="svg-v2 $fg"
for name in "${names[@]}"; do
    src=$(find_icon "$name")
    [ -n "$src" ] && [ -f "$src" ] || exit 1
    srcs+=("$src")
    key="$key $(stat -c '%Y-%s' "$src")"
done

stamp="$CACHE/stamp"
need=0
if [ "$(cat "$stamp" 2>/dev/null || true)" != "$key" ]; then
    need=1
fi
for name in "${names[@]}"; do
    [ -f "$CACHE/${name}.svg" ] || need=1
done

if [ "$need" -eq 1 ]; then
    i=0
    for name in "${names[@]}"; do
        src="${srcs[$i]}"
        python3 - "$src" "$CACHE/${name}.svg" "$fg" <<'PY'
import re, sys
src, dest, fg = sys.argv[1], sys.argv[2], sys.argv[3]
text = open(src, encoding="utf-8").read()
text = re.sub(r'fill="[^"]*"', f'fill="{fg}"', text)
text = re.sub(r'fill:[^;"]+', f'fill:{fg}', text)
open(dest, "w", encoding="utf-8").write(text)
PY
        i=$((i + 1))
    done
    printf '%s\n' "$key" >"$stamp"
fi
printf '%s\n' "$CACHE"
