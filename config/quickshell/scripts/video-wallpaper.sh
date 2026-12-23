#!/usr/bin/env bash
# Play or stop a video wallpaper with mpvpaper.
#   video-wallpaper.sh start /path/to/video
#   video-wallpaper.sh stop
#   video-wallpaper.sh pause yes|no
#   video-wallpaper.sh sync-power
#   video-wallpaper.sh poster /path/to/video
set -u
export PATH="$HOME/.local/bin:$PATH"

RUN="${XDG_RUNTIME_DIR:-/tmp}"
SOCK="$RUN/rice-wallpaper-video.sock"
PIDFILE="$RUN/rice-wallpaper-video.pid"
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/matugen/live-frames"

is_video() {
    case "$(echo "${1##*.}" | tr 'A-Z' 'a-z')" in
        mp4|webm|mkv|mov) return 0 ;;
    esac
    return 1
}

our_pid() {
    local pid cmd
    if [ -f "$PIDFILE" ]; then
        pid=$(cat "$PIDFILE" 2>/dev/null || true)
        if [ -n "$pid" ] && [ -d "/proc/$pid" ]; then
            printf '%s\n' "$pid"
            return 0
        fi
    fi
    for pid in $(pgrep -x mpvpaper || true); do
        cmd=$(tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null || true)
        case "$cmd" in
            *"$SOCK"*) printf '%s\n' "$pid"; return 0 ;;
        esac
    done
    return 1
}

ipc() {
    python3 - "$SOCK" "$1" <<'PY' 2>/dev/null
import socket, sys
s = socket.socket(socket.AF_UNIX)
s.settimeout(2)
s.connect(sys.argv[1])
s.sendall(sys.argv[2].encode() + b"\n")
buf = b""
while b'"error"' not in buf:
    data = s.recv(4096)
    if not data:
        break
    buf += data
for line in buf.decode().splitlines():
    if '"error"' in line:
        print(line)
PY
}

wait_socket() {
    local i
    for i in $(seq 1 60); do
        [ -S "$SOCK" ] && return 0
        sleep 0.05
    done
    return 1
}

on_battery() {
    local d t online found=0
    for d in /sys/class/power_supply/*; do
        [ -r "$d/online" ] || continue
        t=$(cat "$d/type" 2>/dev/null || true)
        [ "$t" = "Mains" ] || continue
        online=$(cat "$d/online" 2>/dev/null || true)
        found=1
        [ "$online" = 1 ] && return 1
    done
    [ "$found" = 1 ]
}

poster_for() {
    local src="$1" stem preview dest
    [ -f "$src" ] || return 1
    if ! is_video "$src"; then
        printf '%s\n' "$src"
        return 0
    fi
    stem=$(basename "$src")
    stem="${stem%.*}"
    preview="$(dirname "$src")/preview-${stem}.jpg"
    if [ -s "$preview" ]; then
        printf '%s\n' "$preview"
        return 0
    fi
    dest="$CACHE/${stem}.jpg"
    mkdir -p "$CACHE"
    if command -v ffmpeg >/dev/null 2>&1 && ffmpeg -nostdin -loglevel error -y -ss 1 -i "$src" -frames:v 1 -q:v 2 "$dest" >/dev/null 2>&1 && [ -s "$dest" ]; then
        printf '%s\n' "$dest"
        return 0
    fi
    if command -v ffmpeg >/dev/null 2>&1 && ffmpeg -nostdin -loglevel error -y -i "$src" -frames:v 1 -q:v 2 "$dest" >/dev/null 2>&1 && [ -s "$dest" ]; then
        printf '%s\n' "$dest"
        return 0
    fi
    return 1
}

stop_video() {
    local pid
    pid=$(our_pid || true)
    if [ -n "${pid:-}" ]; then
        kill "$pid" >/dev/null 2>&1 || true
        for _ in $(seq 1 20); do
            [ -d "/proc/$pid" ] || break
            sleep 0.05
        done
        kill -9 "$pid" >/dev/null 2>&1 || true
    fi
    rm -f "$PIDFILE" "$SOCK"
}

start_video() {
    local src="$1"
    [ -f "$src" ] || return 1
    command -v mpvpaper >/dev/null 2>&1 || {
        echo "mpvpaper not found" >&2
        return 1
    }
    stop_video
    # bottom sits above awww, so a daemon restart does not cover the video.
    # -p pauses when the wallpaper is hidden.
    mpvpaper -f -p -l bottom -o "no-audio loop-file=inf hwdec=auto-safe panscan=1.0 input-ipc-server=$SOCK" '*' "$src" >/dev/null 2>&1
    sleep 0.15
    our_pid >"$PIDFILE" || true
    if on_battery; then
        wait_socket && ipc '{"command": ["set_property", "pause", true]}' >/dev/null || true
    fi
}

pause_video() {
    our_pid >/dev/null || return 1
    wait_socket || return 1
    case "$1" in
        yes) ipc '{"command": ["set_property", "pause", true]}' >/dev/null ;;
        no) ipc '{"command": ["set_property", "pause", false]}' >/dev/null ;;
        *) return 2 ;;
    esac
}

cmd="${1:-}"
shift || true
case "$cmd" in
    start) start_video "${1:?video}" ;;
    stop) stop_video ;;
    pause) pause_video "${1:-}" ;;
    poster) poster_for "${1:?video}" ;;
    sync-power)
        our_pid >/dev/null || exit 0
        if on_battery; then
            pause_video yes || true
        else
            pause_video no || true
        fi
        ;;
    *)
        echo "usage: video-wallpaper.sh start FILE | stop | pause yes|no | poster FILE | sync-power" >&2
        exit 2
        ;;
esac
