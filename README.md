# Hyprland

**An Arch Linux desktop built around Hyprland, AGS, and colors taken from the wallpaper.**
One palette follows the terminal, editor, GTK and Qt apps, notifications, and Firefox.

[![Arch Linux](https://img.shields.io/badge/Arch_Linux-1793D1?style=flat-square&logo=archlinux&logoColor=white)](https://archlinux.org)
[![Hyprland](https://img.shields.io/badge/Hyprland-Lua-58E1FF?style=flat-square)](https://hypr.land)
[![Last commit](https://img.shields.io/github/last-commit/TonyZhang47/Hyprland?style=flat-square&color=9ece6a)](https://github.com/TonyZhang47/Hyprland/commits)

```bash
git clone https://github.com/TonyZhang47/Hyprland.git
cd Hyprland
./install.sh
```

[Highlights](#highlights) · [Install](#install) · [Update](#update) · [Reference](#reference) · [Credits](#credits)

## Highlights

**Wallpaper colors everywhere**
matugen reads the current picture and recolors AGS, Kitty, Rofi, Mako, GTK, Qt, cava, btop, Neovim, and Firefox. A new wallpaper rebuilds the palette.

**Overlays instead of a bar**
AGS draws the launcher, settings, notifications, power screen, VPN list, and wallpaper picker. `F4` shows or hides the desktop overlay. It starts hidden.

**Look settings**
`Super+Shift+comma` opens gaps, blur, rounding, the wallpaper transition, and warm-light warmth. The values are written to `~/.config/hypr/settings.lua` and read on the next config load.

**Wallpapers, still or moving**
Images live in `~/.config/wallpapers`, grouped by folder. Live GIFs live in `~/.config/live-wallpapers`. `Super+Shift+T` opens the picker.

**Firefox on this workspace**
A link opens in the Firefox window already here. If Firefox is only open on another workspace, a new window starts here. `Super+D` moves the current tab into its own floating window.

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

1. **Chaotic-AUR.** AGS's libraries and Spotify come from Chaotic-AUR on the machine this rice came from. Saying yes adds that repo. Saying no builds the same packages with `yay`.
2. **Keyboard.** The binds below are Dvorak. You can keep that or switch Hyprland to US QWERTY.
3. **Monitor.** The built-in panel is named `eDP-1`, at `2880x1800`, scale `1.5`. On that laptop it runs at 120 Hz on power and 60 Hz on battery. Other machines should take the preferred mode.

An optional prompt can install a CPU-boost-off tweak written for an ASUS laptop. Leave that off unless you want it.

The installer also:

* Installs the Hyprland session, AGS, Kitty, Nemo, Rofi, Mako, Firefox Developer Edition, and the tools the keybinds call.
* Detects AMD, Intel, and NVIDIA graphics. AMD and Intel get the open Mesa drivers. NVIDIA drivers are installed only if you say yes.
* Enables NetworkManager when no other network daemon is already running, and enables Bluetooth.
* Copies `config/` to `~/.config/`, the GTK 2 theme file to `~/.gtkrc-2.0`, the local binaries, and the desktop files.
* Rewrites the author's home path (`__HOME__`) to your home directory.
* Enables wallpaper previews, hyprsunset, clipboard history, hardware temperature notices, PipeWire, and the Hyprland polkit agent.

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
| Desktop | AGS clock, calendar, and stats. `F4` shows or hides the overlay |
| Terminal | Kitty, Iosevka Nerd Font Mono |
| Launcher | AGS. `Super+Shift+Space` still opens Rofi's run prompt |
| Files | Nemo |
| Notifications | Mako, with history on `Super+Shift+N` |
| Lock screen | hyprlock and cava bars |
| Wallpaper | `awww` |
| GTK | adw-gtk3-dark |
| Cursor | Bibata Modern Ice |
| Shell prompt | fish, with fastfetch on startup. The login shell is left unchanged |
| Editor | Neovim. Movement is remapped for Dvorak (`n` down, `e` up, `i` right, `u` insert) |
| Browser | Firefox Developer Edition |
| Music | Spotify |

Ghostty config is included. The terminal bind opens Kitty.
Wi-Fi and Bluetooth pickers are still in the control center.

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
| Super + Tab | Every window |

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
| Super + L | Shutdown, reboot, lock, and sleep |
| Super + F | VPN connections |
| Super + D | Detach the current Firefox tab |
| Super + C | Toggle idle lock |
| Super + R | Toggle warm light |
| Super + S | Screenshot region to the clipboard |
| Super + Shift + S | Screenshot region saved to `~/Pictures/Screenshots` |
| Alt + S | Copy text from a screen region |
| Super + Alt + V | Clipboard history |
| F4 | Show or hide the desktop overlay |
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
| `config/ags/` | Overlays and the scripts they call |
| `config/matugen/` | Wallpaper color templates |
| `config/kitty/`, `rofi/`, `mako/` | Programs themed from the wallpaper |
| `config/wallpapers/` | Pictures the picker shows |
| `config/systemd/user/` | Wallpaper previews, hyprsunset, clipboard, hardware watch |
| `home/.gtkrc-2.0` | GTK 2 theme |
| `local-bin/` | ags wrapper, hyprsunset, CSV opener |
| `local-share/applications/` | Firefox, Neovim, and CSV launchers |
| `install.sh` | Installer |

</details>

<details>
<summary>Packages</summary>

Official repositories:

`hyprland` `hypridle` `hyprlock` `hyprsunset` `hyprshutdown` `hyprpolkitagent` `hyprpaper` `hyprshot` `xdg-desktop-portal-hyprland` `xdg-desktop-portal-gtk` `kitty` `rofi` `nemo` `mako` `awww` `matugen` `firefox-developer-edition` `pipewire` `wireplumber` `cava` `btop` `csvlens` `rog-control-center` `grim` `slurp` `wl-clipboard` `tesseract` `jq` `playerctl` `brightnessctl` `adw-gtk-theme` `qt6ct` `nwg-look` `fish` `starship` `fastfetch` `neovim` `ttf-jetbrains-mono-nerd` `ttf-iosevka-nerd` `noto-fonts` `adwaita-fonts`

Chaotic-AUR, or the AUR through yay:

`aylurs-gtk-shell` `libastal-git` `libastal-4-git` `spotify` `bibata-cursor-theme`

`bibata-cursor-theme` is used from Chaotic-AUR here. If your pacman already sees that name, the script installs it with pacman.

</details>

## Credits

- [Hyprland](https://hypr.land), [AGS](https://aylurs.github.io/ags/), [matugen](https://github.com/InioX/matugen), [awww](https://codeberg.org/LGFae/awww)
- [Kitty](https://sw.kovidgoyal.net/kitty/), [Rofi](https://github.com/davatorium/rofi), [Mako](https://github.com/emersion/mako), [Neovim](https://neovim.io)
- The README layout follows [lyne-dots](https://github.com/caioax/lyne-dots)
