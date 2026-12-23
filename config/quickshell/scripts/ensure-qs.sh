#!/usr/bin/env bash
# Login starter. toggle.sh must not wait here.
set -u
QS="$HOME/.local/bin/qs"
CFG="$HOME/.config/quickshell"
UID_NOW="${UID:-$(id -u)}"
RUN="${XDG_RUNTIME_DIR:-/run/user/$UID_NOW}"
LOCK="$RUN/qs-start.lock"
LOG="$RUN/qs-run.log"

mkdir -p "$RUN"
exec 9>"$LOCK"
flock -n 9 || exit 0
if pgrep -u "$UID_NOW" -x quickshell >/dev/null 2>&1 || pgrep -u "$UID_NOW" -x qs >/dev/null 2>&1; then
    exit 0
fi
if [ -f "$HOME/.config/systemd/user/quickshell.service" ] && command -v systemctl >/dev/null 2>&1; then
    systemctl --user start quickshell.service >/dev/null 2>&1 && exit 0
fi
setsid -f "$QS" -p "$CFG" >>"$LOG" 2>&1
exit 0
