# Hyprland

**An Arch Linux desktop built around Hyprland, Quickshell, and colors taken from the wallpaper.**
One palette follows the terminal, GTK and Qt apps, notifications, and Firefox.

[![Arch Linux](https://img.shields.io/badge/Arch_Linux-1793D1?style=flat-square&logo=archlinux&logoColor=white)](https://archlinux.org)
[![Hyprland](https://img.shields.io/badge/Hyprland-Lua-58E1FF?style=flat-square)](https://hypr.land)
[![Last commit](https://img.shields.io/github/last-commit/TonyZhang47/Hyprland?style=flat-square&color=9ece6a)](https://github.com/TonyZhang47/Hyprland/commits)

```bash
git clone https://github.com/TonyZhang47/Hyprland.git
cd Hyprland
./install.sh
```

[Highlights](#highlights) · [Install](#install) · [Update](#update) · [Reference](#reference)

## Highlights

**Wallpaper colors everywhere**
matugen reads the current picture and recolors Quickshell, Kitty, Rofi, Mako, GTK, Qt, and Firefox. A new wallpaper rebuilds the palette.

**Overlays instead of a bar**
Quickshell draws the launcher, settings, notifications, power screen, VPN list, wallpaper picker, and Super+Tab overview. The overview shows each live window as its own card.

**Scroll that keeps moving**
A Hyprland plugin carries a touchpad fling after the fingers lift. Browsers keep their own scrolling. Kitty uses its own momentum. The first login builds the plugin.

**Look settings**
`Super+Shift+comma` opens gaps, blur, rounding, the wallpaper transition, and warm-light warmth. The values are written to `~/.config/hypr/settings.lua` and read on the next config load.

**Wallpapers, still or moving**
Images live in `~/.config/wallpapers`, grouped by folder. Live GIFs and videos live in `~/.config/live-wallpapers`. Drop an `.mp4`, `.webm`, `.mkv`, or `.mov` there, or in a folder one level down. `Super+Shift+T` opens the picker.

**Memory guard**
A user service watches available RAM. If a process starts filling memory, it is stopped before the desktop freezes. Slice caps keep leftover jobs from growing without a limit.

**Battery guard**
A user service warns at 20% and 15%, even when a charger is connected but can't keep up. At 5%, if the battery is still draining, it closes heavy apps.

**Stats overlay**
`Super+Alt+Z` shows GPU, CPU, RAM, and battery readings in a box you can drag. Double-click the box to put it back in the corner. In a game running MangoHud, the same keys toggle MangoHud. MangoHud is optional, and `~/.config/MangoHud/MangoHud.conf` sets up the control socket this needs.

**Zen Browser on this workspace**
A link opens in the Zen window already here. If Zen is only open on another workspace, a new window starts here. `Super+D` moves the current Firefox Developer Edition tab into its own floating window.

**Install once, then update**
The installer asks its questions first, then copies the configs. Replaced files go to `~/.local/share/hyprland-rice-backup-<date>`. Later, `./install.sh --configs` copies the configs again.

## Install

**Requirements:** an Arch Linux system that already boots, a user with `sudo`, and an internet connection. The script does not partition a disk or create a user.

```bash
git clone https://github.com/TonyZhang47/Hyprland.git
cd Hyprland
./install.sh
```

`./install.sh` asks which mode to run. You can also pass a flag:

| Command | What it does |
| --- | --- |
| `./install.sh` | Asks, then installs |
| `./install.sh --full` | Packages and configs |
| `./install.sh --configs` | Configs only. Use this after `git pull` |
| `./install.sh --packages` | Packages only |
| add `--yes` | Keep Dvorak, use the display's preferred mode, enable Chaotic-AUR if those packages are missing |

During a full install the script also asks:

1. **Chaotic-AUR.** mpvpaper and the Bibata cursor come from Chaotic-AUR on the machine this rice came from. Saying yes adds that repo. Saying no builds the same packages with `yay`.
2. **Keyboard.** The binds below are Dvorak. You can keep that or switch Hyprland to US QWERTY.
3. **Monitor.** The session starts on the display's preferred mode and scale 1. Change `monitor_mode`, `monitor_scale`, and `monitor_rate` in `~/.config/hypr/settings.lua` if the picture is the wrong size.

The installer also:

* Installs the Hyprland session, Quickshell, Kitty, Rofi, Mako, Zen Browser, Firefox Developer Edition, and the tools the keybinds call.
* Detects AMD, Intel, and NVIDIA graphics. AMD and Intel get the open Mesa drivers. NVIDIA drivers are installed only if you say yes.
* Enables NetworkManager when no other network daemon is already running, and enables Bluetooth.
* Copies `config/` to `~/.config/`, the GTK 2 theme file to `~/.gtkrc-2.0`, the local binaries, and the desktop files. Wallpapers already in `~/.config/wallpapers` and `~/.config/live-wallpapers` stay where they are.
* Rewrites `__HOME__` in the copied configs to your home directory.
* Enables Quickshell, wallpaper previews, hyprsunset, clipboard history, PipeWire, and the Hyprland polkit agent. It also turns on notices for hardware temperature, terminal input, account lockouts, low battery, and system health, which covers disk space, updates, failed services, and Wi-Fi.

Editor, browser, and git profiles are not in this repo.

### After it finishes

From a TTY:

```bash
Hyprland
```

A display manager can start the Hyprland session instead.

### Black screen on login

The monitor settings in `~/.config/hypr/settings.lua` may not match the panel. Switch to a TTY with `Ctrl+Alt+F3`, then edit `monitor_mode` and `monitor_scale` there.

## Update

```bash
cd Hyprland
git pull
./install.sh --configs
```

`--packages` installs anything new. `--full` does both.

## Reference

<details>
<summary>Desktop</summary>

| Piece | Choice |
| --- | --- |
| Window manager | Hyprland, configured in Lua. Dwindle layout, blur, gaps, rounded corners |
| Desktop | Quickshell launcher, settings, notifications, and Super+Tab overview |
| Terminal | Kitty, Iosevka Nerd Font Mono. `Ctrl+Shift+A` selects the current command |
| Launcher | Quickshell. `Super+Shift+Space` still opens Rofi's run prompt |
| Files | The desktop default, opened with `xdg-open` |
| Notifications | Mako, with history on `Super+Shift+N` |
| Lock screen | hyprlock |
| Power screen | Clock, weather, stats, and the current wallpaper, with shutdown, reboot, lock, and sleep |
| Wallpaper | `awww` for stills and GIFs, `mpvpaper` for videos |
| GTK | adw-gtk3-dark |
| Cursor | Bibata Modern Ice |
| Editor | Neovim with LazyVim |
| Browser | Zen Browser |
| Task manager | htop, on `Super+I` |

The terminal bind opens Kitty.
Wi-Fi and Bluetooth live in look settings.

</details>

<details>
<summary>Keybindings</summary>

Dvorak is the layout these letters assume. If the installer switched you to QWERTY, the same letters are in the QWERTY positions.

**Apps**

| Keys | Action |
| --- | --- |
| Super + comma | Kitty |
| Super + E | Home folder |
| Super + T | Zen Browser |
| Super + Space | App launcher |
| Super + Shift + Space | Rofi run |

**Windows**

| Keys | Action |
| --- | --- |
| Super + apostrophe | Close window |
| Super + H | Float, or leave fullscreen and tile |
| Super + B | Fullscreen |
| Click a fullscreen window | Send floating windows behind it |
| Super + M / Z | Focus left / right and raise the window |
| Super + V / W | Focus up / down and raise the window |
| Super + Shift + M / Z | Move the window left / right |
| Super + Shift + V / W | Move the window up / down |
| Super + arrows | Send Alt+arrow to the focused app |
| Super + drag | Move a window |
| Super + Shift + drag | Resize a window |
| Alt + Tab | Last two windows on this workspace |
| Super + Tab | Overview of every desktop |

**Workspaces**

| Keys | Action |
| --- | --- |
| Super + 1–0 | Go to workspace 1–10 |
| Super + Shift + 1–0 | Move the window to that workspace |
| Super + scroll | Next / previous workspace |

**Shell**

| Keys | Action |
| --- | --- |
| Super + Shift + T | Wallpaper picker |
| Super + Shift + comma | Look settings |
| Super + Shift + N | Notification history |
| Super + Shift + A | Machine specs |
| Super + I | Task manager |
| Super + Alt + Z | Stats overlay, or MangoHud in a game |
| Super + L | Power screen, with the clock and machine stats |
| Super + F | VPN connections |
| Super + D | Detach the current Firefox tab |
| Super + C | Toggle idle lock |
| Super + R | Toggle warm light |
| Super + S | Screenshot region to the clipboard |
| Super + Shift + S | Screenshot region saved to `~/Pictures/Screenshots` |
| Alt + S | Copy text from a screen region |
| Super + Alt + V | Clipboard history |
| Escape | Close a panel, picker, or notification |

**Media**

| Keys | Action |
| --- | --- |
| Volume Up / Down | Volume up / down |
| Mute | Mute |
| Mic Mute | Mute microphone |
| Brightness Up / Down | Brightness up / down |
| Next / Previous | Next / previous track |
| Pause or Play | Play / pause |

</details>

<details>
<summary>Repository layout</summary>

| Path | Contents |
| --- | --- |
| `config/hypr/` | Compositor, lock screen, idle, and scripts |
| `config/quickshell/` | Overlays and the scripts they call |
| `config/matugen/` | Wallpaper color templates |
| `config/kitty/`, `rofi/`, `mako/` | Programs themed from the wallpaper |
| `config/wallpapers/` | Pictures the picker shows |
| `config/rice/cssreload.c` | GTK module so open GTK windows can recolor without closing |
| `config/systemd/user/` | Quickshell, wallpaper previews, hyprsunset, clipboard, hardware watch, terminal input notices, account lock watch, system watch, battery guard, memory guard, RAM caps |
| `home/.gtkrc-2.0` | GTK 2 theme |
| `local-bin/` | qs wrapper and hyprsunset |
| `local-share/applications/` | Zen, Firefox, and Neovim launchers |
| `install.sh` | Installer |

</details>

<details>
<summary>Packages</summary>

Official repositories:

`hyprland` `hypridle` `hyprlock` `hyprsunset` `hyprshutdown` `hyprpolkitagent` `hyprpaper` `hyprshot` `xdg-desktop-portal-hyprland` `xdg-desktop-portal-gtk` `kitty` `rofi` `mako` `quickshell` `awww` `matugen` `ffmpeg` `firefox-developer-edition` `pipewire` `wireplumber` `grim` `slurp` `wl-clipboard` `tesseract` `jq` `playerctl` `brightnessctl` `adw-gtk-theme` `qt6ct` `fastfetch` `neovim` `pacman-contrib` `ripgrep` `fd` `tree-sitter-cli` `unzip` `htop` `xdg-utils` `ttf-jetbrains-mono-nerd` `ttf-iosevka-nerd` `noto-fonts` `adwaita-fonts` `make` `git`

Chaotic-AUR, or the AUR through yay:

`bibata-cursor-theme` `mpvpaper` `zen-browser-bin`

`bibata-cursor-theme` is used from Chaotic-AUR here. If your pacman already sees that name, the script installs it with pacman.

</details>
