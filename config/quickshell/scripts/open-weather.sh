#!/usr/bin/env bash
# Open the Local forecast. gnome-weather if installed, otherwise NWS.
export PATH="$HOME/.local/bin:$PATH"
NWS='https://forecast.weather.gov/MapClick.php?lat=0.0&lon=0.0'

if command -v gnome-weather >/dev/null 2>&1; then
    setsid -f gnome-weather >/dev/null 2>&1
    exit 0
fi

exec "$HOME/.config/quickshell/scripts/open.sh" firefox-developer-edition "$NWS"
