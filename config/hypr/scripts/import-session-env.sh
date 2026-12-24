#!/usr/bin/env bash
# dbus apps are shared across ttys. only publish this session while its VT is up.

set -u

VARS=(WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE DISPLAY XDG_CURRENT_DESKTOP XDG_RUNTIME_DIR)

foreground_vt() {
    cat /sys/class/tty/tty0/active 2>/dev/null || true
}

session_vt() {
    if [[ -n "${XDG_VTNR:-}" ]]; then
        printf 'tty%s\n' "$XDG_VTNR"
    fi
}

env_display() {
    systemctl --user show-environment | sed -n 's/^WAYLAND_DISPLAY=//p'
}

proc_display() {
    tr '\0' '\n' < "/proc/$1/environ" 2>/dev/null | sed -n 's/^WAYLAND_DISPLAY=//p'
}

compositor_alive() {
    # hyprland doesn't have WAYLAND_DISPLAY in its own environ
    local pid vt
    for pid in $(pgrep -x Hyprland || true); do
        vt=$(tr '\0' '\n' < "/proc/$pid/environ" 2>/dev/null | sed -n 's/^XDG_VTNR=//p')
        if [[ -n "${XDG_VTNR:-}" && "$vt" == "$XDG_VTNR" ]]; then
            return 0
        fi
    done
    return 1
}

publish_env() {
    if command -v dbus-update-activation-environment >/dev/null 2>&1; then
        dbus-update-activation-environment --systemd "${VARS[@]}"
    else
        systemctl --user import-environment "${VARS[@]}"
    fi
}

# A file manager started on another VT can keep that display.
release_foreign_files() {
    local pid disp
    for pid in $(pgrep -x nemo || true) $(pgrep -x nautilus || true) $(pgrep -x thunar || true) $(pgrep -x dolphin || true); do
        disp=$(proc_display "$pid")
        if [[ "$disp" != "$WAYLAND_DISPLAY" ]]; then
            kill "$pid" 2>/dev/null || true
        fi
    done
}

move_portals() {
    systemctl --user reset-failed \
        xdg-desktop-portal.service \
        xdg-desktop-portal-gtk.service \
        xdg-desktop-portal-hyprland.service || true
    systemctl --user restart \
        xdg-desktop-portal.service \
        xdg-desktop-portal-gtk.service \
        xdg-desktop-portal-hyprland.service
}

claim_session() {
    publish_env
    release_foreign_files
    move_portals
}

sync_if_foreground() {
    local fg mine
    fg=$(foreground_vt)
    mine=$(session_vt)
    [[ -n "$mine" && "$fg" == "$mine" ]] || return 0
    [[ -n "${WAYLAND_DISPLAY:-}" ]] || return 0
    compositor_alive || return 0

    if [[ "$(env_display)" != "$WAYLAND_DISPLAY" ]]; then
        claim_session
        return 0
    fi

    release_foreign_files
    if ! systemctl --user is-active --quiet xdg-desktop-portal-gtk.service; then
        local now
        now=$(date +%s)
        if (( now - last_portal_try > 30 )); then
            last_portal_try=$now
            systemctl --user reset-failed xdg-desktop-portal-gtk.service || true
            systemctl --user restart xdg-desktop-portal-gtk.service || true
        fi
    fi
}

last_portal_try=0

if [[ "${1:-}" == "--watch" ]]; then
    lock="/tmp/hypr-import-env-${HYPRLAND_INSTANCE_SIGNATURE:-$$}.lock"
    echo $$ > "$lock"
    trap 'rm -f "$lock"' EXIT
    while true; do
        compositor_alive || exit 0
        sleep 1
        sync_if_foreground
    done
fi

sync_if_foreground

lock="/tmp/hypr-import-env-${HYPRLAND_INSTANCE_SIGNATURE:-$$}.lock"
if [[ -f "$lock" ]] && kill -0 "$(cat "$lock" 2>/dev/null)" 2>/dev/null; then
    exit 0
fi
setsid -f "$0" --watch >/dev/null 2>&1
