#!/usr/bin/env bash
# Push the current wallpaper palette into every app that can follow it.
set -euo pipefail
export PATH="$HOME/.local/bin:$PATH"

# nwg-look left these as symlinks into the system theme
for css in "$HOME/.config/gtk-3.0/gtk.css" "$HOME/.config/gtk-4.0/gtk.css"; do
    if [ -L "$css" ]; then
        rm -f "$css"
    fi
done

link_firefox() {
    local profile="$1"
    local chrome="$profile/chrome"
    local theme="$HOME/.config/firefox-theme"
    [ -d "$profile" ] || return 0
    # firefox skips a symlinked chrome dir
    if [ -L "$chrome" ]; then
        rm -f "$chrome"
    fi
    mkdir -p "$chrome"
    for f in userChrome.css userContent.css colors.css; do
        [ -f "$theme/$f" ] || continue
        rm -f "$chrome/$f"
        cp -f "$theme/$f" "$chrome/$f"
    done
    cp -f "$theme/user.js" "$profile/user.js"
}

# color-mode, not whatever the last wallpaper happened to be
COLOR_MODE=$(tr -d '[:space:]' <"$HOME/.config/rice/color-mode" 2>/dev/null || true)
if [ "$COLOR_MODE" = light ]; then
    COLOR_SCHEME=prefer-light
    GTK_THEME=adw-gtk3
    GTK_THEME_ALT=Adwaita
    TOOLBAR_THEME=1
    SYSTEM_DARK=0
    CONTENT_SCHEME=1
else
    COLOR_MODE=dark
    COLOR_SCHEME=prefer-dark
    GTK_THEME=adw-gtk3-dark
    GTK_THEME_ALT=Adwaita-dark
    TOOLBAR_THEME=0
    SYSTEM_DARK=1
    CONTENT_SCHEME=0
fi

userjs="$HOME/.config/firefox-theme/user.js"
if [ -f "$userjs" ]; then
    sed -i \
        -e "s/\(browser.theme.toolbar-theme\", \)[0-9]/\1${TOOLBAR_THEME}/" \
        -e "s/\(ui.systemUsesDarkTheme\", \)[0-9]/\1${SYSTEM_DARK}/" \
        -e "s/\(layout.css.prefers-color-scheme.content-override\", \)[0-9]/\1${CONTENT_SCHEME}/" \
        "$userjs"
fi

link_firefox "$HOME/.config/mozilla/firefox/wh2fn9ni.dev-edition-default"
link_firefox "$HOME/.config/mozilla/firefox/j1fhq2y8.default-release"
link_firefox "$HOME/.config/mozilla/firefox/044cb1z1.default"

python3 "$HOME/.config/ags/scripts/apply-app-theme.py" || true

# gtk-dark.css wins over gtk.css if it's still the stock symlink
sync_gtk_dark() {
    local css="$1/gtk.css"
    local dark="$1/gtk-dark.css"
    [ -f "$css" ] || return 0
    if [ -L "$dark" ]; then
        rm -f "$dark"
    fi
    cp -f "$css" "$dark"
}
sync_gtk_dark "$HOME/.config/gtk-3.0"
sync_gtk_dark "$HOME/.config/gtk-4.0"

if command -v gsettings >/dev/null 2>&1; then
    gsettings set org.gnome.desktop.interface font-name 'Iosevka Nerd Font Mono 11' >/dev/null 2>&1 || true
    gsettings set org.gnome.desktop.interface document-font-name 'Iosevka Nerd Font Mono 11' >/dev/null 2>&1 || true
    gsettings set org.gnome.desktop.interface monospace-font-name 'Iosevka Nerd Font Mono 11' >/dev/null 2>&1 || true
    gsettings set org.gnome.desktop.interface color-scheme "$COLOR_SCHEME" >/dev/null 2>&1 || true
    gsettings set org.gnome.desktop.interface gtk-application-prefer-dark-theme "$([ "$COLOR_MODE" = dark ] && echo true || echo false)" >/dev/null 2>&1 || true
    # nemo reads the cinnamon theme name
    gsettings set org.cinnamon.desktop.interface gtk-theme "$GTK_THEME" >/dev/null 2>&1 || true
    gsettings set org.cinnamon.desktop.interface icon-theme Adwaita >/dev/null 2>&1 || true
    # flip the name so apps actually reload the css
    gsettings set org.gnome.desktop.interface gtk-theme "$GTK_THEME_ALT" >/dev/null 2>&1 || true
    gsettings set org.gnome.desktop.interface gtk-theme "$GTK_THEME" >/dev/null 2>&1 || true
fi

# gsettings doesn't touch these
set_kv() {
    local file="$1" key="$2" value="$3"
    [ -f "$file" ] || return 0
    if grep -q "^${key}=" "$file"; then
        sed -i "s|^${key}=.*|${key}=${value}|" "$file"
    else
        printf '%s=%s\n' "$key" "$value" >> "$file"
    fi
}
prefer=0
[ "$COLOR_MODE" = dark ] && prefer=1
for ini in "$HOME/.config/gtk-3.0/settings.ini" "$HOME/.config/gtk-4.0/settings.ini"; do
    set_kv "$ini" gtk-theme-name "$GTK_THEME"
    set_kv "$ini" gtk-application-prefer-dark-theme "$prefer"
done
xs="$HOME/.config/xsettingsd/xsettingsd.conf"
if [ -f "$xs" ]; then
    sed -i "s|^Net/ThemeName .*|Net/ThemeName \"$GTK_THEME\"|" "$xs" || true
    if pid=$(pgrep -nx xsettingsd 2>/dev/null); then
        kill -HUP "$pid" >/dev/null 2>&1 || true
    fi
fi

# the file dialog keeps the palette it started with
if command -v systemctl >/dev/null 2>&1; then
    systemctl --user restart xdg-desktop-portal-gtk.service >/dev/null 2>&1 || true
fi

# nemo doesn't reread gtk.css
if pgrep -x nemo >/dev/null 2>&1; then
    nemo_args=$(ps -o args= -C nemo | head -n 1)
    pkill -x nemo >/dev/null 2>&1 || true
    for _ in 1 2 3 4 5 6 7 8 9 10; do
        pgrep -x nemo >/dev/null 2>&1 || break
        sleep 0.15
    done
    # shellcheck disable=SC2086
    setsid -f ${nemo_args:-nemo} >/dev/null 2>&1 || true
fi
