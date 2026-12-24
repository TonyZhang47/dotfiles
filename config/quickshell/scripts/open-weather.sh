#!/usr/bin/env bash
# Open the local forecast. gnome-weather if installed, otherwise NWS or Open-Meteo.
export PATH="$HOME/.local/bin:$PATH"

if command -v gnome-weather >/dev/null 2>&1; then
    setsid -f gnome-weather >/dev/null 2>&1
    exit 0
fi

LOC=$(python3 "$HOME/.config/quickshell/scripts/weather_location.py" 2>/dev/null || true)
if [ -z "$LOC" ]; then
    exec "$HOME/.config/quickshell/scripts/open.sh" firefox-developer-edition "https://open-meteo.com/"
fi

LAT=$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["lat"])' "$LOC")
LON=$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["lon"])' "$LOC")
URL="https://forecast.weather.gov/MapClick.php?lat=${LAT}&lon=${LON}"
exec "$HOME/.config/quickshell/scripts/open.sh" firefox-developer-edition "$URL"
