#!/usr/bin/env bash
# Toggle a Quickshell panel. Starts the shell if it is not running.
set -u
WIN="${1:?window name}"
QS="$HOME/.local/bin/qs"
CFG="$HOME/.config/quickshell"
UID_NOW="${UID:-$(id -u)}"
RUN="${XDG_RUNTIME_DIR:-/run/user/$UID_NOW}"
READY="$RUN/qs-ready"
LOCK="$RUN/qs-start.lock"
LOG="$RUN/qs-run.log"

qs_pid() {
    pgrep -u "$UID_NOW" -x quickshell >/dev/null 2>&1 || pgrep -u "$UID_NOW" -x qs >/dev/null 2>&1
}

start_qs() {
    mkdir -p "$RUN"
    exec 9>"$LOCK"
    flock -n 9 || return 0
    if ! qs_pid; then
        if [ -f "$HOME/.config/systemd/user/quickshell.service" ] && command -v systemctl >/dev/null 2>&1; then
            systemctl --user start quickshell.service >/dev/null 2>&1 || setsid -f "$QS" -p "$CFG" >>"$LOG" 2>&1
        else
            setsid -f "$QS" -p "$CFG" >>"$LOG" 2>&1
        fi
    fi
}

if ! qs_pid; then
    rm -f "$READY"
    start_qs
fi

i=0
while [ "$i" -lt 80 ]; do
    [ -f "$READY" ] && break
    sleep 0.1
    i=$((i + 1))
done

timeout 1.2 "$QS" ipc call shell toggle "$WIN" >/dev/null 2>&1
exit 0
