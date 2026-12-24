#!/usr/bin/env python3
"""Resolve a weather location without baking a city into the repo.

Order:
  1. ~/.config/rice/location.json  {"lat", "lon", "city", "timezone"}
  2. WEATHER_LAT / WEATHER_LON / WEATHER_CITY / WEATHER_TZ
  3. A public IP lookup, cached under XDG_RUNTIME_DIR
"""
from __future__ import annotations

import json
import os
import urllib.request
from pathlib import Path

HOME = Path.home()
CONFIG = HOME / ".config/rice/location.json"
CACHE = Path(os.environ.get("XDG_RUNTIME_DIR", "/tmp")) / "qs-weather-location.json"
UA = "hyprland-rice/1.0 (desktop weather)"
TIMEOUT = 8


def _clean(data: dict) -> dict | None:
    try:
        lat = float(data["lat"])
        lon = float(data["lon"])
    except (KeyError, TypeError, ValueError):
        return None
    if not (-90 <= lat <= 90 and -180 <= lon <= 180):
        return None
    city = str(data.get("city") or "Local").strip() or "Local"
    timezone = str(data.get("timezone") or "auto").strip() or "auto"
    return {"lat": lat, "lon": lon, "city": city, "timezone": timezone}


def from_config() -> dict | None:
    if not CONFIG.is_file():
        return None
    try:
        data = json.loads(CONFIG.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return None
    return _clean(data) if isinstance(data, dict) else None


def from_env() -> dict | None:
    lat = os.environ.get("WEATHER_LAT")
    lon = os.environ.get("WEATHER_LON")
    if not lat or not lon:
        return None
    return _clean(
        {
            "lat": lat,
            "lon": lon,
            "city": os.environ.get("WEATHER_CITY", "Local"),
            "timezone": os.environ.get("WEATHER_TZ", "auto"),
        }
    )


def from_cache() -> dict | None:
    if not CACHE.is_file():
        return None
    try:
        data = json.loads(CACHE.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return None
    return _clean(data) if isinstance(data, dict) else None


def from_ip() -> dict | None:
    req = urllib.request.Request(
        "https://ipapi.co/json/",
        headers={"User-Agent": UA, "Accept": "application/json"},
    )
    with urllib.request.urlopen(req, timeout=TIMEOUT) as resp:
        raw = json.loads(resp.read().decode())
    if not isinstance(raw, dict) or raw.get("error"):
        return None
    return _clean(
        {
            "lat": raw.get("latitude"),
            "lon": raw.get("longitude"),
            "city": raw.get("city") or raw.get("region") or "Local",
            "timezone": raw.get("timezone") or "auto",
        }
    )


def write_cache(data: dict) -> None:
    tmp = CACHE.with_suffix(".tmp")
    tmp.write_text(json.dumps(data), encoding="utf-8")
    tmp.replace(CACHE)


def load() -> dict | None:
    for getter in (from_config, from_env, from_cache):
        data = getter()
        if data:
            return data
    try:
        data = from_ip()
    except Exception:
        data = None
    if data:
        write_cache(data)
    return data


if __name__ == "__main__":
    loc = load()
    if not loc:
        raise SystemExit(1)
    print(json.dumps(loc), flush=True)
