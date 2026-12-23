#!/usr/bin/env bash
# Keep wallpaper folders in sync with Super+G / Super+Shift+T and theme caches.
#   static: ~/.config/wallpapers  (jpg/png/webp)  Super+G
#   live:   ~/.config/live-wallpapers (gif/webp/mp4/webm/mkv/mov) Super+Shift+T
#   --live  sync only the live folder
#   --one FILE  sync a single file
# Bound to a watcher on Hyprland start. Safe to run by hand.

set -euo pipefail
STATIC_DIR="$HOME/.config/wallpapers"
LIVE_DIR="$HOME/.config/live-wallpapers"
STATIC_CACHE="$HOME/.cache/matugen/wallpapers"
LIVE_CACHE="$HOME/.cache/matugen/live-wallpapers"
PICKER_DIR=""
LOCK="${XDG_RUNTIME_DIR:-/tmp}/wallpaper-sync.lock"
CURRENT_FILE="$STATIC_DIR/.current"

KIND="all"
ONE=""
while [ $# -gt 0 ]; do
    case "$1" in
        --live) KIND="live"; shift ;;
        --static) KIND="static"; shift ;;
        --one) ONE="${2:-}"; shift 2 ;;
        *) shift ;;
    esac
done

mkdir -p "$STATIC_DIR" "$LIVE_DIR" "$STATIC_CACHE" "$LIVE_CACHE"

stem_of() {
    local base
    base=$(basename "$1")
    echo "${base%.*}"
}

ext_lower() {
    echo "${1##*.}" | tr 'A-Z' 'a-z'
}

is_static() {
    local base ext
    base=$(basename "$1")
    case "$base" in
        preview-*|.current|.*) return 1 ;;
    esac
    ext=$(ext_lower "$base")
    case "$ext" in
        jpg|jpeg|png|webp) return 0 ;;
        *) return 1 ;;
    esac
}

is_live() {
    local base ext
    base=$(basename "$1")
    case "$base" in
        preview-*|.current|README|README.txt|.*) return 1 ;;
    esac
    ext=$(ext_lower "$base")
    case "$ext" in
        gif|webp|mp4|webm|mkv|mov) return 0 ;;
        *) return 1 ;;
    esac
}

source_static() {
    "$HOME/.config/quickshell/scripts/resolve-wallpaper.sh" "$1"
}

source_live() {
    "$HOME/.config/quickshell/scripts/resolve-wallpaper.sh" "live:$1"
}

theme_source() {
    local src="$1" ext still
    ext=$(ext_lower "$src")
    case "$ext" in
        gif|mp4|webm|mkv|mov) ;;
        *)
            printf '%s\n' "$src"
            return 0
            ;;
    esac
    still="$(dirname "$src")/preview-$(stem_of "$src").jpg"
    if [ -f "$still" ]; then
        printf '%s\n' "$still"
        return 0
    fi
    printf '%s\n' "$src"
}

make_preview() {
    local src="$1" dest="$2"
    [ -f "$dest" ] && return 0
    local ext
    ext=$(ext_lower "$src")
    case "$ext" in
        gif)
            command -v magick >/dev/null || return 0
            magick "${src}[0]" -resize '600x400^' -gravity center -extent 600x400 -quality 85 "$dest"
            ;;
        mp4|webm|mkv|mov)
            command -v ffmpeg >/dev/null || return 0
            ffmpeg -nostdin -loglevel error -y -ss 1 -i "$src" -frames:v 1 \
                -vf "scale=600:400:force_original_aspect_ratio=increase,crop=600:400" -q:v 3 "$dest" \
                || ffmpeg -nostdin -loglevel error -y -i "$src" -frames:v 1 \
                    -vf "scale=600:400:force_original_aspect_ratio=increase,crop=600:400" -q:v 3 "$dest"
            ;;
        *)
            command -v magick >/dev/null || return 0
            magick "$src" -resize '600x400^' -gravity center -extent 600x400 -quality 85 "$dest"
            ;;
    esac
}

theme_ready() {
    python3 - "$1" "$HOME/.config/quickshell/scripts/ensure-contrast.py" <<'PY'
import importlib.util
import json
import sys

spec = importlib.util.spec_from_file_location("ensure_contrast", sys.argv[2])
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
data = json.load(open(sys.argv[1], encoding="utf-8"))
sys.exit(0 if not module.check(data) else 1)
PY
}

make_theme() {
    local src="$1" dest="$2" tmp theme_src
    if [ -s "$dest" ] && [ "$dest" -nt "$src" ] && theme_ready "$dest"; then
        return 0
    fi
    command -v matugen >/dev/null || return 0
    theme_src=$(theme_source "$src")
    tmp=$(mktemp)
    if matugen image -m dark --source-color-index 0 --dry-run -q -j hex "$theme_src" >"$tmp" 2>/dev/null \
        && python3 "$HOME/.config/quickshell/scripts/ensure-contrast.py" "$tmp" >/dev/null; then
        mv "$tmp" "$dest"
    else
        rm -f "$tmp"
    fi
}

each_image() {
    local dir="$1" kind="$2" f sub
    shopt -s nullglob
    for f in "$dir"/*; do
        [ -f "$f" ] || continue
        if [ "$kind" = live ]; then
            is_live "$f" || continue
        else
            is_static "$f" || continue
        fi
        printf '%s\n' "$f"
    done
    for sub in "$dir"/*/; do
        [ -d "$sub" ] || continue
        for f in "$sub"*; do
            [ -f "$f" ] || continue
            if [ "$kind" = live ]; then
                is_live "$f" || continue
            else
                is_static "$f" || continue
            fi
            printf '%s\n' "$f"
        done
    done
}

list_static_stems() {
    local f
    while IFS= read -r f; do
        [ -n "$f" ] || continue
        stem_of "$f"
    done < <(each_image "$STATIC_DIR" static) | sort -Vu
}

refresh_picker() {
    return 0
}

switch_if_current_missing() {
    local current=""
    if [ -f "$CURRENT_FILE" ]; then
        current=$(head -n 1 "$CURRENT_FILE")
    fi
    if [ -n "$current" ] && [ -f "$current" ]; then
        return 0
    fi
    local first
    first=$(list_static_stems | head -n 1)
    [ -n "$first" ] || return 0
    "$HOME/.config/quickshell/scripts/update-color.sh" "$first" >/dev/null 2>&1 || true
}

sync_static_one() {
    local src="$1" stem
    is_static "$src" || return 0
    [ -f "$src" ] || return 0
    stem=$(stem_of "$src")
    make_preview "$src" "$(dirname "$src")/preview-${stem}.jpg"
    make_theme "$src" "$STATIC_CACHE/${stem}.json"
}

sync_live_one() {
    local src="$1" stem
    is_live "$src" || return 0
    [ -f "$src" ] || return 0
    stem=$(stem_of "$src")
    make_preview "$src" "$(dirname "$src")/preview-${stem}.jpg"
    make_theme "$src" "$LIVE_CACHE/${stem}.json"
}

# A preview is kept only beside its picture. The same file name in another folder does not count.
image_beside() {
    local dir="$1" stem="$2" kind="$3" ext
    dir=${dir%/}
    if [ "$kind" = live ]; then
        for ext in gif GIF webp WEBP mp4 MP4 webm WEBM mkv MKV mov MOV; do
            [ -f "$dir/$stem.$ext" ] && return 0
        done
    else
        for ext in jpg jpeg png webp JPG JPEG PNG WEBP; do
            [ -f "$dir/$stem.$ext" ] && return 0
        done
    fi
    return 1
}

cleanup_static() {
    shopt -s nullglob
    local f stem dir
    for dir in "$STATIC_DIR" "$STATIC_DIR"/*/; do
        [ -d "$dir" ] || continue
        for f in "$dir"/preview-*.jpg; do
            stem=$(basename "$f")
            stem=${stem#preview-}
            stem=${stem%.jpg}
            if ! image_beside "$dir" "$stem" static; then
                rm -f "$f"
            fi
        done
    done
    for f in "$STATIC_CACHE"/*.json; do
        [ -e "$f" ] || continue
        stem=$(basename "$f" .json)
        if ! source_static "$stem" >/dev/null; then
            rm -f "$f"
        fi
    done
}

cleanup_live() {
    shopt -s nullglob
    local f stem dir
    for dir in "$LIVE_DIR" "$LIVE_DIR"/*/; do
        [ -d "$dir" ] || continue
        for f in "$dir"/preview-*.jpg; do
            stem=$(basename "$f")
            stem=${stem#preview-}
            stem=${stem%.jpg}
            if ! image_beside "$dir" "$stem" live; then
                rm -f "$f"
            fi
        done
    done
    for f in "$LIVE_CACHE"/*.json; do
        [ -e "$f" ] || continue
        stem=$(basename "$f" .json)
        if ! source_live "$stem" >/dev/null; then
            rm -f "$f"
        fi
    done
}

sync_static_all() {
    local f
    while IFS= read -r f; do
        [ -n "$f" ] || continue
        sync_static_one "$f"
    done < <(each_image "$STATIC_DIR" static)
    cleanup_static
}

sync_live_all() {
    local f
    while IFS= read -r f; do
        [ -n "$f" ] || continue
        sync_live_one "$f"
    done < <(each_image "$LIVE_DIR" live)
    cleanup_live
}

exec 9>"$LOCK"
flock 9

if [ -n "$ONE" ]; then
    case "$ONE" in
        "$LIVE_DIR"/*) sync_live_one "$ONE"; cleanup_live ;;
        *) sync_static_one "$ONE"; cleanup_static ;;
    esac
    switch_if_current_missing
    refresh_picker
    exit 0
fi

if [ "$KIND" = "static" ] || [ "$KIND" = "all" ]; then
    sync_static_all
fi
if [ "$KIND" = "live" ] || [ "$KIND" = "all" ]; then
    sync_live_all
fi
switch_if_current_missing
refresh_picker
