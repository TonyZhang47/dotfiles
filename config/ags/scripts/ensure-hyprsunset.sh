#!/usr/bin/env bash
# Start hyprsunset if needed, then wait until hyprctl can talk to it.
export PATH="$HOME/.local/bin:$PATH"
BIN="${HOME}/.local/bin/hyprsunset"
[ -x "$BIN" ] || BIN=$(command -v hyprsunset || true)
[ -n "$BIN" ] || exit 1

sunset_up() {
    local run sig
    run="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
    sig="${HYPRLAND_INSTANCE_SIGNATURE:-}"
    if [ -z "$sig" ]; then
        sig=$(ls -1 "$run/hypr" 2>/dev/null | head -n 1 || true)
    fi
    [ -n "$sig" ] && [ -S "$run/hypr/$sig/.hyprsunset.sock" ]
}

if ! sunset_up; then
    # A background tty must not publish its display over the session on screen.
    # import-session-env.sh does that only for the foreground VT.
    fg=$(cat /sys/class/tty/tty0/active 2>/dev/null || true)
    mine="tty${XDG_VTNR:-}"
    if [ -n "$XDG_VTNR" ] && [ "$fg" = "$mine" ]; then
        "$HOME/.config/hypr/scripts/import-session-env.sh" || true
        if ! systemctl --user start hyprsunset.service >/dev/null 2>&1; then
            pgrep -x hyprsunset >/dev/null || setsid -f "$BIN" >/dev/null 2>&1
        fi
    else
        setsid -f "$BIN" >/dev/null 2>&1 || true
    fi
    for _ in $(seq 1 20); do
        sunset_up && break
        sleep 0.1
    done
fi
sunset_up
