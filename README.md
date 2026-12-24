# Hyprland

**An Arch Linux desktop built around Hyprland, Quickshell, and colors taken from the wallpaper.**
One palette follows the terminal, editor, GTK and Qt apps, notifications, and Firefox.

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
matugen reads the current picture and recolors Quickshell, Kitty, Rofi, Mako, GTK, Qt, cava, btop, Neovim, and Firefox. A new wallpaper rebuilds the palette.

**Overlays instead of a bar**
Quickshell draws the launcher, settings, notifications, power screen, VPN list, wallpaper picker, and Super+Tab overview.

**Scroll that keeps moving**
A Hyprland plugin carries a touchpad fling after the fingers lift. Browsers keep their own scrolling. Kitty uses its own momentum. The first login builds the plugin.

**Look settings**
`Super+Shift+comma` opens gaps, blur, rounding, the wallpaper transition, and warm-light warmth. The values are written to `~/.config/hypr/settings.lua` and read on the next config load.

**Wallpapers, still or moving**
Images live in `~/.config/wallpapers`, grouped by folder. Live GIFs and videos live in `~/.config/live-wallpapers`. Drop an `.mp4`, `.webm`, `.mkv`, or `.mov` there, or in a folder one level down. `Super+Shift+T` opens the picker.

**Firefox on this workspace**
A link opens in the Firefox window already here. If Firefox is only open on another workspace, a new window starts here. `Super+D` moves the current tab into its own floating window.

**Wayland, and the GPU that drives the panel**
Spotify, Discord, Slack, Obsidian, Code, Cursor, Heroic, and Orca start on native Wayland. On a laptop whose screen is wired to the AMD GPU, they also stay on that GPU.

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

1. **Chaotic-AUR.** Spotify, mpvpaper, and the Bibata cursor come from Chaotic-AUR on the machine this rice came from. Saying yes adds that repo. Saying no builds the same packages with `yay`.
2. **Keyboard.** The binds below are Dvorak. You can keep that or switch Hyprland to US QWERTY.
3. **Monitor.** The built-in panel is named `eDP-1`, at `2880x1800`, scale `1.5`. On that laptop it runs at 120 Hz on power and 60 Hz on battery. Other machines should take the preferred mode.

An optional prompt can install a CPU-boost-off tweak written for an ASUS laptop. Leave that off unless you want it.

The installer also:

* Installs the Hyprland session, Quickshell, Kitty, Nemo, Rofi, Mako, Firefox Developer Edition, and the tools the keybinds call.
* Detects AMD, Intel, and NVIDIA graphics. AMD and Intel get the open Mesa drivers. NVIDIA drivers are installed only if you say yes.
* Enables NetworkManager when no other network daemon is already running, and enables Bluetooth.
* Copies `config/` to `~/.config/`, the GTK 2 theme file to `~/.gtkrc-2.0`, the local binaries, and the desktop files. Wallpapers already in `~/.config/wallpapers` and `~/.config/live-wallpapers` stay where they are.
* Rewrites the author's home path (`__HOME__`) to your home directory.
* Points Electron apps at this machine's AMD render node. If the machine has no AMD GPU, that override is removed.
* Enables Quickshell, wallpaper previews, hyprsunset, clipboard history, hardware temperature notices, terminal input notices, PipeWire, and the Hyprland polkit agent.

Spotify's login and editor, browser, and git profiles are not in this repo. Log into Spotify yourself.

### After it finishes

From a TTY:

```bash
Hyprland
```

A display manager can start the Hyprland session instead.

The styled prompt is fish:

```bash
fish
# or, to make it the login shell:
chsh -s /usr/bin/fish
```

### Black screen on login

The monitor settings in `~/.config/hypr/settings.lua` may not match the panel. Switch to a TTY with `Ctrl+Alt+F3`, then either edit `monitor_mode` and `monitor_scale` there or run `./install.sh --configs` and accept the preferred mode.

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
| Files | Nemo |
| Notifications | Mako, with history on `Super+Shift+N` |
| Lock screen | hyprlock and cava bars |
| Power screen | Clock, weather, stats, and the current wallpaper, with shutdown, reboot, lock, and sleep |
| Wallpaper | `awww` for stills and GIFs, `mpvpaper` for videos |
| GTK | adw-gtk3-dark |
| Cursor | Bibata Modern Ice |
| Shell prompt | fish, with fastfetch on startup. The login shell is left unchanged |
| Editor | Neovim. Movement is remapped for Dvorak (`n` down, `e` up, `i` right, `u` insert) |
| Browser | Firefox Developer Edition |
| Music | Spotify |

Ghostty config is included. The terminal bind opens Kitty.
Wi-Fi and Bluetooth live in look settings.

</details>

<details>
<summary>Keybindings</summary>

Dvorak is the layout these letters assume. If the installer switched you to QWERTY, the same letters are in the QWERTY positions.

**Apps**

| Keys | Action |
| --- | --- |
| Super + comma | Kitty |
| Super + E | Nemo |
| Super + T | Firefox Developer Edition |
| Super + J | Spotify |
| Super + semicolon | Notion calendar in Firefox |
| Super + A | ROG Control Center |
| Super + Space | App launcher |
| Super + Shift + Space | Rofi run |

**Windows**

| Keys | Action |
| --- | --- |
| Super + apostrophe | Close window |
| Super + H | Float, or leave fullscreen and tile |
| Super + B | Fullscreen |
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
| `config/rice/cssreload.c` | GTK module so Nemo can recolor without closing |
| `config/systemd/user/` | Quickshell, wallpaper previews, hyprsunset, clipboard, hardware watch, terminal input notices |
| `home/.gtkrc-2.0` | GTK 2 theme |
| `local-bin/` | qs wrapper, hyprsunset, CSV opener, and Wayland launchers for Discord, Slack, and Orca |
| `local-share/applications/` | Firefox, Neovim, CSV, Spotify, and the Electron launchers |
| `install.sh` | Installer |

</details>

<details>
<summary>Packages</summary>

Official repositories:

`hyprland` `hypridle` `hyprlock` `hyprsunset` `hyprshutdown` `hyprpolkitagent` `hyprpaper` `hyprshot` `xdg-desktop-portal-hyprland` `xdg-desktop-portal-gtk` `kitty` `rofi` `nemo` `mako` `quickshell` `awww` `matugen` `ffmpeg` `firefox-developer-edition` `pipewire` `wireplumber` `cava` `btop` `csvlens` `rog-control-center` `grim` `slurp` `wl-clipboard` `tesseract` `jq` `playerctl` `brightnessctl` `adw-gtk-theme` `qt6ct` `nwg-look` `fish` `starship` `fastfetch` `neovim` `ttf-jetbrains-mono-nerd` `ttf-iosevka-nerd` `noto-fonts` `adwaita-fonts` `make` `git`

Chaotic-AUR, or the AUR through yay:

`spotify` `bibata-cursor-theme` `mpvpaper`

`bibata-cursor-theme` is used from Chaotic-AUR here. If your pacman already sees that name, the script installs it with pacman.

</details>
