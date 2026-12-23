#!/usr/bin/env bash
# WireGuard picker. Profiles live in NetworkManager.
set -u
export PATH="$HOME/.local/bin:$PATH"

THEME="$HOME/.config/rofi/config-vpn.rasi"
MUTED=$(sed -n 's/^RICE_MUTED=//p' "$HOME/.config/rice/colors.env" 2>/dev/null | head -n 1)
[ -n "$MUTED" ] || MUTED="#c5a999"

notify() {
    "$HOME/.config/quickshell/scripts/notify.sh" VPN "$1" "${2:-}"
}

# $1 is the line under the title. Rows are read from stdin.
# A row is "value\0display\x1fwhat you see".
pick() {
    rofi -dmenu -i -markup-rows -config "$THEME" -mesg "$1" -p ""
}

if ! command -v nmcli >/dev/null 2>&1; then
    notify "VPN" "NetworkManager is not available."
    exit 1
fi

if ! command -v wg >/dev/null 2>&1; then
    notify "VPN" "Install wireguard-tools, then open this again."
    exit 1
fi

# Bring every other WireGuard profile down so only one tunnel is up.
others_down() {
    local keep="$1" name type active
    while IFS=: read -r name type active; do
        [ "$type" = "wireguard" ] || continue
        [ "$active" = "yes" ] || continue
        [ "$name" = "$keep" ] && continue
        nmcli connection down "$name" >/dev/null 2>&1 || true
    done < <(nmcli -t -f NAME,TYPE,ACTIVE connection show)
}

is_wireguard() {
    grep -q '^\[Interface\]' "$1" 2>/dev/null && grep -q '^PrivateKey' "$1" 2>/dev/null
}

choose_file() {
    local -a files=()
    local dir file label folder
    for dir in "$HOME/Downloads" "$HOME/Documents" "$HOME/Desktop"; do
        [ -d "$dir" ] || continue
        while IFS= read -r file; do
            is_wireguard "$file" || continue
            files+=("$file")
        done < <(find "$dir" -maxdepth 2 -type f -name '*.conf' 2>/dev/null | sort)
    done

    if [ ${#files[@]} -eq 0 ]; then
        notify "VPN" "No WireGuard file in Downloads, Documents, or Desktop."
        return 1
    fi

    {
        for file in "${files[@]}"; do
            label=$(basename "$file" .conf)
            folder=$(basename "$(dirname "$file")")
            printf '%s\0display\x1f%s  <span foreground="%s" size="small">%s</span>\n' \
                "$file" "$label" "$MUTED" "$folder"
        done
    } | pick "Choose a config"
}

import_config() {
    local file name err
    file=$(choose_file) || return 0
    file=${file%%$'\n'*}
    [ -f "$file" ] || return 0
    name=$(basename "$file" .conf)
    err=$(nmcli connection import type wireguard file "$file" 2>&1) || {
        notify "VPN" "Could not import ${name}." "${err%%$'\n'*}"
        return 0
    }
    nmcli connection modify "$name" connection.autoconnect no >/dev/null 2>&1 || true
    others_down "$name"
    if err=$(nmcli -w 25 connection up "$name" 2>&1); then
        notify "VPN" "Connected" "$name"
    else
        notify "VPN" "Imported, but it did not connect." "${err%%$'\n'*}"
    fi
}

declare -a names=()
declare -a states=()

while IFS=: read -r name type on; do
    [ "$type" = "wireguard" ] || continue
    names+=("$name")
    states+=("$on")
done < <(nmcli -t -f NAME,TYPE,ACTIVE connection show)

if [ ${#names[@]} -eq 0 ]; then
    message="No tunnels yet. Import a .conf to add one."
else
    message="One tunnel at a time."
fi

chosen=$(
    {
        printf 'import\0display\x1fImport a config\n'
        for i in "${!names[@]}"; do
            if [ "${states[$i]}" = "yes" ]; then
                printf 'down\x1f%s\0display\x1f%s  <span foreground="%s" size="small">connected</span>\n' \
                    "${names[$i]}" "${names[$i]}" "$MUTED"
            else
                printf 'up\x1f%s\0display\x1f%s\n' "${names[$i]}" "${names[$i]}"
            fi
        done
    } | pick "$message"
) || exit 0
[ -n "$chosen" ] || exit 0

action=${chosen%%$'\x1f'*}
name=${chosen#*$'\x1f'}

case "$action" in
    import)
        import_config
        ;;
    down)
        if nmcli connection down "$name" >/dev/null 2>&1; then
            notify "VPN" "Disconnected" "$name"
        else
            notify "VPN" "Could not disconnect" "$name"
        fi
        ;;
    up)
        others_down "$name"
        if err=$(nmcli -w 25 connection up "$name" 2>&1); then
            notify "VPN" "Connected" "$name"
        else
            notify "VPN" "Could not connect" "${err%%$'\n'*}"
        fi
        ;;
esac
