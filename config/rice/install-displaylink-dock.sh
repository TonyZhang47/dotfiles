#!/bin/bash
# Keep DisplayLink off until a DisplayLink dock (USB vendor 17e9) is attached.
set -euo pipefail

SRC=__HOME__/.config/rice/displaylink-dock
install -m755 "$SRC" /usr/local/sbin/displaylink-dock

# Package udev rules already start/stop displaylink.service on plug/unplug.
# Do not start it at boot when nothing is attached.
systemctl disable displaylink.service >/dev/null

# evdi is loaded by displaylink.service when a dock is present.
cat >/etc/modules-load.d/evdi.conf <<'EOF'
# Loaded on demand by displaylink.service when a DisplayLink dock is attached.
EOF

mkdir -p /etc/systemd/system/displaylink.service.d
cat >/etc/systemd/system/displaylink.service.d/ondemand.conf <<'EOF'
[Service]
# Drop the virtual DRM cards after the dock is gone.
ExecStopPost=/usr/local/sbin/displaylink-dock stop-evdi
EOF

cat >/etc/systemd/system/displaylink-dock.service <<'EOF'
[Unit]
Description=Start DisplayLink only when a DisplayLink dock is attached
After=systemd-udev-settle.service
Wants=systemd-udev-settle.service

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/displaylink-dock sync

[Install]
WantedBy=multi-user.target
EOF

mkdir -p /etc/pacman.d/hooks
cat >/etc/pacman.d/hooks/displaylink-dock.hook <<'EOF'
[Trigger]
Operation = Install
Operation = Upgrade
Type = Package
Target = displaylink
Target = evdi-dkms

[Action]
Description = Keep DisplayLink on-demand after package updates
When = PostTransaction
Exec = /usr/local/sbin/displaylink-dock-reapply
EOF

install -m755 /dev/stdin /usr/local/sbin/displaylink-dock-reapply <<'EOF'
#!/bin/bash
set -euo pipefail
systemctl disable displaylink.service >/dev/null || true
cat >/etc/modules-load.d/evdi.conf <<'CONF'
# Loaded on demand by displaylink.service when a DisplayLink dock is attached.
CONF
systemctl daemon-reload
/usr/local/sbin/displaylink-dock sync
EOF

systemctl daemon-reload
systemctl enable displaylink-dock.service
/usr/local/sbin/displaylink-dock sync
