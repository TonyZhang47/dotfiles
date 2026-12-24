#!/usr/bin/env bash
# Install this Hyprland desktop on an existing Arch Linux system.
# Run from your user account: ./install.sh
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
MODE=""
ASSUME_YES=0
BACKUP=""

PACMAN_PKGS=(
  hyprland hypridle hyprlock hyprsunset hyprshutdown hyprpolkitagent hyprpaper hyprshot
  xdg-desktop-portal xdg-desktop-portal-hyprland xdg-desktop-portal-gtk
  kitty rofi nemo mako quickshell
  playerctl brightnessctl grim slurp wl-clipboard tesseract tesseract-data-eng
  pipewire pipewire-alsa pipewire-pulse wireplumber pavucontrol
  cava gtk3 gtk4 gcc pkgconf make git
  pixman libdrm pango libinput systemd-libs wayland libxkbcommon
  imagemagick ffmpeg inotify-tools curl jq
  ttf-iosevka-nerd ttf-jetbrains-mono-nerd
  noto-fonts noto-fonts-cjk noto-fonts-emoji adwaita-fonts
  adw-gtk-theme
  networkmanager bluez bluez-utils wireguard-tools
  starship fastfetch neovim fish
  qt6ct qt5ct nwg-look nwg-displays
  power-profiles-daemon
  mpv btop bluetui csvlens rog-control-center
  awww matugen firefox-developer-edition polkit
)

# Present in Chaotic-AUR on the machine this rice came from.
# pacman is used when the package is already visible; otherwise yay builds it.
AUR_PKGS=(
  spotify
  bibata-cursor-theme
  mpvpaper
)

CONFIG_DIRS=(
  quickshell bottom btop cava easyeffects fastfetch firefox-theme fish fontconfig
  ghostty gtk-3.0 gtk-4.0 hypr kitty mako matugen mpv
  nemo nmrs nvim nwg-displays nwg-look qt5ct qt6ct rice rofi rog
  xsettingsd yazi zsh
)

CONFIG_FILES=(
  cursor-flags.conf code-flags.conf spotify-flags.conf
  kdeglobals mimeapps.list pavucontrol.ini starship.toml user-dirs.dirs user-dirs.locale
)

usage() {
  cat <<EOF
Usage: ./install.sh [--full | --configs | --packages] [--yes]

  --full       Install packages and copy configs
  --configs    Copy configs only
  --packages   Install packages only
  --yes        Accept the recommended prompts (Chaotic-AUR if needed,
               keep Dvorak, use the display's preferred mode)

With no flags, the script asks what to do.
EOF
}

log() { printf '\n==> %s\n' "$*"; }

confirm() {
  local prompt=$1 default=${2:-n} reply
  if [[ "$ASSUME_YES" == 1 || ! -t 0 ]]; then
    [[ "$default" == y ]]
    return
  fi
  if [[ "$default" == y ]]; then
    read -rp "$prompt [Y/n] " reply || true
    [[ -z "${reply:-}" || "$reply" =~ ^[Yy] ]]
  else
    read -rp "$prompt [y/N] " reply || true
    [[ "${reply:-}" =~ ^[Yy] ]]
  fi
}

need_arch() {
  if [[ "$(id -u)" -eq 0 ]]; then
    echo "Run this as your user, not as root. The script will call sudo for packages." >&2
    exit 1
  fi
  if ! command -v pacman >/dev/null 2>&1 || [[ ! -f /etc/arch-release ]]; then
    echo "This installer is for Arch Linux." >&2
    exit 1
  fi
  if ! command -v sudo >/dev/null 2>&1; then
    echo "sudo is required." >&2
    exit 1
  fi
}

choose_mode() {
  if [[ -n "$MODE" ]]; then
    return
  fi
  if [[ ! -t 0 ]]; then
    echo "Pass --full, --configs, or --packages." >&2
    exit 1
  fi
  cat <<EOF

Install this Hyprland desktop.

  1) Full install     packages and configs
  2) Configs only     copy the layout, leave packages alone
  3) Packages only    install software, leave configs alone

EOF
  local choice
  read -rp "Choice [1]: " choice || true
  case "${choice:-1}" in
    1|full) MODE=full ;;
    2|configs) MODE=configs ;;
    3|packages) MODE=packages ;;
    *) echo "Unknown choice." >&2; exit 1 ;;
  esac
}

enable_chaotic() {
  if grep -q '^\[chaotic-aur\]' /etc/pacman.conf 2>/dev/null; then
    return
  fi
  local missing=0 pkg
  for pkg in "${AUR_PKGS[@]}"; do
    if ! pacman -Si "$pkg" &>/dev/null; then
      missing=1
      break
    fi
  done
  if [[ "$missing" -eq 0 ]]; then
    return
  fi
  log "Chaotic-AUR"
  echo "Spotify, mpvpaper, and the Bibata cursor are published on Chaotic-AUR."
  echo "Without that repo, yay will build them from the AUR."
  if ! confirm "Enable Chaotic-AUR?" y; then
    return
  fi
  sudo pacman-key --recv-key 3056513887B78AEB --keyserver keyserver.ubuntu.com
  sudo pacman-key --lsign-key 3056513887B78AEB
  sudo pacman -U --noconfirm \
    'https://cdn-mirror.chaotic.cx/chaotic-aur/chaotic-keyring.pkg.tar.zst' \
    'https://cdn-mirror.chaotic.cx/chaotic-aur/chaotic-mirrorlist.pkg.tar.zst'
  if ! grep -q '^\[chaotic-aur\]' /etc/pacman.conf; then
    printf '\n[chaotic-aur]\nInclude = /etc/pacman.d/chaotic-mirrorlist\n' | sudo tee -a /etc/pacman.conf >/dev/null
  fi
  sudo pacman -Sy
}

install_yay() {
  if command -v yay >/dev/null 2>&1; then
    return
  fi
  log "Installing yay"
  sudo pacman -S --needed --noconfirm git base-devel
  local tmp
  tmp=$(mktemp -d)
  git clone https://aur.archlinux.org/yay-bin.git "$tmp/yay-bin"
  (cd "$tmp/yay-bin" && makepkg -si --noconfirm)
  rm -rf "$tmp"
}

gpu_packages() {
  local line pkgs=()
  line=$(lspci -nn 2>/dev/null | grep -Ei 'vga|3d|display' || true)
  if grep -qiE 'amd|ati|radeon' <<<"$line"; then
    pkgs+=(mesa vulkan-radeon)
  fi
  if grep -qi intel <<<"$line"; then
    pkgs+=(mesa vulkan-intel intel-media-driver)
  fi
  if grep -qi nvidia <<<"$line"; then
    echo "NVIDIA hardware detected." >&2
    if confirm "Install nvidia-open-dkms and nvidia-utils?" n; then
      pkgs+=(nvidia-open-dkms nvidia-utils)
    else
      echo "Skipping the NVIDIA driver. Install it yourself if the session has no picture." >&2
    fi
  fi
  if [[ ${#pkgs[@]} -eq 0 ]]; then
    pkgs+=(mesa)
  fi
  printf '%s\n' "${pkgs[@]}" | awk '!seen[$0]++'
}

install_packages() {
  log "Packages"
  enable_chaotic
  local gpu extra=() pkg
  mapfile -t gpu < <(gpu_packages)
  sudo pacman -S --needed --noconfirm "${PACMAN_PKGS[@]}" "${gpu[@]}"
  for pkg in "${AUR_PKGS[@]}"; do
    if pacman -Si "$pkg" &>/dev/null; then
      sudo pacman -S --needed --noconfirm "$pkg"
    else
      extra+=("$pkg")
    fi
  done
  if [[ ${#extra[@]} -gt 0 ]]; then
    install_yay
    yay -S --needed --noconfirm "${extra[@]}"
  fi
  if systemctl is-active --quiet systemd-networkd || systemctl is-active --quiet iwd; then
    echo "A network daemon is already running. NetworkManager is installed for the Wi-Fi menu and was left stopped."
  else
    sudo systemctl enable --now NetworkManager.service
  fi
  sudo systemctl enable --now bluetooth.service || true
}

backup_path() {
  local src=$1 rel
  [[ -e "$src" ]] || return 0
  mkdir -p "$BACKUP"
  rel=${src#"$HOME"/}
  mkdir -p "$BACKUP/$(dirname "$rel")"
  mv "$src" "$BACKUP/$rel"
}

copy_configs() {
  log "Configs"
  if [[ -e "$HOME/.config/hypr/hyprland.lua" ]]; then
    echo "Existing Hyprland config found at ~/.config/hypr."
    if ! confirm "Replace the desktop configs shipped in this repo? A backup is kept." y; then
      echo "Config copy skipped."
      return 1
    fi
  fi
  BACKUP="$HOME/.local/share/hyprland-rice-backup-$(date +%Y%m%d-%H%M%S)"
  local dir dest
  for dir in "${CONFIG_DIRS[@]}"; do
    [[ -d "$ROOT/config/$dir" ]] || continue
    dest="$HOME/.config/$dir"
    backup_path "$dest"
    mkdir -p "$(dirname "$dest")"
    cp -a "$ROOT/config/$dir" "$dest"
  done
  if [[ -d "$HOME/.config/ags" ]]; then
    backup_path "$HOME/.config/ags"
  fi
  mkdir -p "$HOME/.config/wallpapers" "$HOME/.config/live-wallpapers"
  # Keep every picture already on disk. New files from the repo are added beside them.
  cp -an "$ROOT/config/wallpapers/." "$HOME/.config/wallpapers/"
  if [[ -d "$ROOT/config/live-wallpapers" ]]; then
    cp -an "$ROOT/config/live-wallpapers/." "$HOME/.config/live-wallpapers/"
  fi
  mkdir -p "$HOME/.config/systemd/user"
  cp -a "$ROOT/config/systemd/user/." "$HOME/.config/systemd/user/"
  mkdir -p "$HOME/.config/mozilla/native-messaging-hosts" \
           "$HOME/.mozilla/native-messaging-hosts"
  cp -a "$ROOT/config/mozilla/native-messaging-hosts/rice_theme.json" \
    "$HOME/.config/mozilla/native-messaging-hosts/rice_theme.json"
  cp -a "$ROOT/config/mozilla/native-messaging-hosts/rice_theme.json" \
    "$HOME/.mozilla/native-messaging-hosts/rice_theme.json"
  local file
  for file in "${CONFIG_FILES[@]}"; do
    [[ -f "$ROOT/config/$file" ]] || continue
    backup_path "$HOME/.config/$file"
    cp -a "$ROOT/config/$file" "$HOME/.config/$file"
  done
  if [[ -f "$HOME/.gtkrc-2.0" ]]; then
    backup_path "$HOME/.gtkrc-2.0"
  fi
  cp -a "$ROOT/home/.gtkrc-2.0" "$HOME/.gtkrc-2.0"
  mkdir -p "$HOME/.local/bin" "$HOME/.local/share/fonts" "$HOME/.local/share/applications" \
           "$HOME/.config/obsidian"
  cp -a "$ROOT/local-bin/qs" "$HOME/.local/bin/qs"
  cp -a "$ROOT/local-bin/hyprsunset" "$HOME/.local/bin/hyprsunset"
  cp -a "$ROOT/local-bin/csvlens-open" "$HOME/.local/bin/csvlens-open"
  cp -a "$ROOT/local-bin/discord" "$HOME/.local/bin/discord"
  cp -a "$ROOT/local-bin/slack" "$HOME/.local/bin/slack"
  cp -a "$ROOT/local-bin/orca" "$HOME/.local/bin/orca"
  if [[ -f "$ROOT/config/obsidian/user-flags.conf" ]]; then
    cp -a "$ROOT/config/obsidian/user-flags.conf" "$HOME/.config/obsidian/user-flags.conf"
  fi
  if [[ -d "$ROOT/local-share/fonts" ]]; then
    cp -a "$ROOT/local-share/fonts/." "$HOME/.local/share/fonts/"
  fi
  cp -a "$ROOT/local-share/applications/." "$HOME/.local/share/applications/"
  rewrite_home
  tune_hyprland
  tune_gpu
  chmod +x "$HOME/.local/bin/qs" "$HOME/.local/bin/hyprsunset" "$HOME/.local/bin/csvlens-open" \
    "$HOME/.local/bin/discord" "$HOME/.local/bin/slack" "$HOME/.local/bin/orca" \
    "$HOME/.config/rice/build-cssreload.sh"
  "$HOME/.config/rice/build-cssreload.sh" || echo "Nemo will keep its old colors until cssreload builds. Install gtk3 and gcc, then run ~/.config/rice/build-cssreload.sh"
  find "$HOME/.config/quickshell/scripts" "$HOME/.config/hypr/scripts" "$HOME/.config/rice" \
    -type f \( -name '*.sh' -o -name '*.py' \) -exec chmod +x {} +
  command -v fc-cache >/dev/null && fc-cache -f >/dev/null || true
  if [[ -n "$BACKUP" && -d "$BACKUP" ]]; then
    echo "Previous configs were moved to $BACKUP"
  fi
}

rewrite_home() {
  [[ "$HOME" == __HOME__ ]] && return 0
  local paths=() dir file
  for dir in "${CONFIG_DIRS[@]}" wallpapers live-wallpapers; do
    [[ -e "$HOME/.config/$dir" ]] && paths+=("$HOME/.config/$dir")
  done
  for file in "${CONFIG_FILES[@]}"; do
    [[ -f "$HOME/.config/$file" ]] && paths+=("$HOME/.config/$file")
  done
  paths+=(
    "$HOME/.gtkrc-2.0"
    "$HOME/.local/share/applications"
    "$HOME/.local/bin/qs"
    "$HOME/.local/bin/discord"
    "$HOME/.local/bin/slack"
    "$HOME/.local/bin/orca"
    "$HOME/.config/obsidian/user-flags.conf"
    "$HOME/.config/systemd/user/hyprsunset.service"
    "$HOME/.config/systemd/user/wallpaper-watch.service"
    "$HOME/.config/systemd/user/clip-history.service"
    "$HOME/.config/systemd/user/hardware-watch.service"
    "$HOME/.config/systemd/user/terminal-input-watch.service"
    "$HOME/.config/systemd/user/quickshell.service"
    "$HOME/.config/mozilla/native-messaging-hosts/rice_theme.json"
    "$HOME/.mozilla/native-messaging-hosts/rice_theme.json"
  )
  local f
  while IFS= read -r -d '' f; do
    sed -i "s|__HOME__|$HOME|g" "$f"
  done < <(grep -rIlZ --binary-files=without-match '__HOME__' "${paths[@]}" || true)
}

tune_hyprland() {
  local file="$HOME/.config/hypr/hyprland.lua"
  [[ -f "$file" ]] || return 0
  echo
  echo "Keyboard: this rice uses Dvorak. The key letters below follow that layout."
  if confirm "Keep Dvorak?" y; then
    :
  else
    sed -i 's/opt("kb_variant", "dvorak")/opt("kb_variant", "")/' "$file"
    sed -i 's/kb_variant = "dvorak"/kb_variant = ""/' "$HOME/.config/hypr/settings.lua"
    echo "Hyprland keyboard variant set to US QWERTY."
  fi
  echo
  echo "Monitor: the built-in panel is eDP-1, 2880x1800 @ 120Hz, scale 1.5."
  echo "On that laptop, unplugging power switches that panel to 60 Hz."
  if confirm "Use this display's preferred mode and scale 1 instead?" y; then
    sed -i \
      -e 's/output   = "eDP-1"/output   = ""/' \
      -e 's/opt("monitor_mode", "2880x1800")/opt("monitor_mode", "preferred")/' \
      -e 's/opt("monitor_scale", 1.5)/opt("monitor_scale", 1)/' \
      "$file"
    sed -i \
      -e 's/monitor_mode = "2880x1800"/monitor_mode = "preferred"/' \
      -e 's/monitor_scale = 1.50/monitor_scale = 1/' \
      "$HOME/.config/hypr/settings.lua"
    echo "Monitor set to preferred mode, scale 1. Edit ~/.config/hypr/settings.lua if the picture is the wrong size."
  fi
}

amd_render_node() {
  local link pci vendor
  for link in /dev/dri/by-path/pci-*-render; do
    [[ -e "$link" ]] || continue
    pci=$(basename "$link")
    pci=${pci#pci-}
    pci=${pci%-render}
    vendor=$(cat "/sys/bus/pci/devices/$pci/vendor" 2>/dev/null || true)
    if [[ "$vendor" == "0x1002" ]]; then
      printf '%s\n' "$link"
      return 0
    fi
  done
  return 1
}

tune_gpu() {
  local author="pci-0000:65:00.0-render"
  local node="" files=() file
  node=$(amd_render_node || true)
  files=(
    "$HOME/.config/code-flags.conf"
    "$HOME/.config/cursor-flags.conf"
    "$HOME/.config/spotify-flags.conf"
    "$HOME/.config/obsidian/user-flags.conf"
    "$HOME/.local/bin/discord"
    "$HOME/.local/bin/slack"
    "$HOME/.local/bin/orca"
    "$HOME/.local/share/applications/heroic.desktop"
  )
  if [[ -n "$node" ]]; then
    node=$(basename "$node")
    if [[ "$node" != "$author" ]]; then
      for file in "${files[@]}"; do
        [[ -f "$file" ]] || continue
        sed -i "s|$author|$node|g" "$file"
      done
    fi
    return 0
  fi
  # No AMD render node. Drop the laptop override and the Mesa GL pins.
  for file in "${files[@]}"; do
    [[ -f "$file" ]] || continue
    sed -i '/--render-node-override=/d' "$file"
  done
  if [[ -f "$HOME/.config/hypr/hyprland.lua" ]]; then
    sed -i \
      -e '/Laptop panel is on the AMD GPU/d' \
      -e '/LIBVA_DRIVER_NAME/d' \
      -e '/__GLX_VENDOR_LIBRARY_NAME/d' \
      "$HOME/.config/hypr/hyprland.lua"
  fi
}

enable_user_services() {
  log "User services"
  systemctl --user daemon-reload || true
  systemctl --user enable wallpaper-watch.service hyprsunset.service clip-history.service hardware-watch.service terminal-input-watch.service quickshell.service || true
  systemctl --user enable pipewire.service pipewire-pulse.service wireplumber.service || true
  systemctl --user enable hyprpolkitagent.service || true
  systemctl --user start wallpaper-watch.service hyprsunset.service clip-history.service hardware-watch.service terminal-input-watch.service \
    pipewire.service pipewire-pulse.service wireplumber.service \
    hyprpolkitagent.service || echo "User services are enabled. They start with the graphical session."
}

cpu_boost() {
  [[ -x "$HOME/.config/rice/install-cpu-boost-off.sh" ]] || return 0
  echo
  echo "Optional: keep CPU boost off across boot and sleep. This was written for an ASUS laptop."
  if confirm "Install that tweak?" n; then
    sudo "$HOME/.config/rice/install-cpu-boost-off.sh"
  fi
}

finish() {
  cat <<EOF

Desktop files are in place.

Start Hyprland from a TTY with:  Hyprland
Or pick the Hyprland session in your display manager.

The shell prompt lives in fish. Your login shell was left as it is.
Run fish, or change it with:  chsh -s /usr/bin/fish

Super+comma opens Kitty. Super+E opens Nemo. Super+Space opens the app launcher.
Super+Shift+T picks a wallpaper. Stills live in ~/.config/wallpapers. Videos live in ~/.config/live-wallpapers.
Super+C toggles the idle lock. Super+R toggles warm light.
Super+L opens power, clock, and stats. Super+Shift+comma opens look settings.
Super+Alt+V opens clipboard history. Super+Tab opens the desktop overview.
Super+F opens VPN connections. Super+D detaches the current Firefox tab. Super+I opens the task manager.

The binds are written for Dvorak unless you switched the layout during install.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --full) MODE=full ;;
    --configs) MODE=configs ;;
    --packages) MODE=packages ;;
    --yes) ASSUME_YES=1 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage; exit 1 ;;
  esac
  shift
done

need_arch
choose_mode

case "$MODE" in
  full)
    install_packages
    if copy_configs; then
      enable_user_services
      cpu_boost
      finish
    fi
    ;;
  configs)
    if copy_configs; then
      enable_user_services
      finish
    fi
    ;;
  packages)
    install_packages
    ;;
esac
