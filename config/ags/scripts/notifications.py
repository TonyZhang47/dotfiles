#!/usr/bin/env python3
"""Active mako notifications plus the dismissed history, as JSON."""

import json
import re
import subprocess

import gi

gi.require_version("Gio", "2.0")
from gi.repository import Gio

try:
    gi.require_version("GioUnix", "2.0")
    from gi.repository import GioUnix

    DesktopAppInfo = GioUnix.DesktopAppInfo
except (ValueError, ImportError):
    DesktopAppInfo = Gio.DesktopAppInfo

HINTS = (
    ("bright", "display-brightness-symbolic"),
    ("battery", "battery-symbolic"),
    ("power", "battery-symbolic"),
    ("screenshot", "camera-photo-symbolic"),
    ("hyprshot", "camera-photo-symbolic"),
    ("volume", "audio-volume-high-symbolic"),
    ("warm", "weather-clear-night-symbolic"),
    ("network", "network-wireless-symbolic"),
    ("bluetooth", "bluetooth-symbolic"),
    ("hardware", "sensors-temperature-symbolic"),
)


def pick(item, *keys):
    for key in keys:
        if key not in item:
            continue
        value = item[key]
        if isinstance(value, dict) and "data" in value:
            value = value["data"]
        if value is None or isinstance(value, (list, dict)):
            continue
        text = str(value).strip()
        if text:
            return text
    return ""


def plain(text):
    text = re.sub(r"<[^>]+>", "", text)
    return (
        text.replace("&amp;", "&")
        .replace("&lt;", "<")
        .replace("&gt;", ">")
        .replace("&quot;", '"')
        .replace("&#39;", "'")
        .strip()
    )


def hinted(app):
    low = app.lower()
    for key, icon in HINTS:
        if key in low:
            return icon
    return ""


def icon_name(desktop, app_icon, app):
    if app_icon and not app_icon.startswith("/") and app_icon != "image-missing":
        return app_icon
    if desktop:
        entry = desktop if desktop.endswith(".desktop") else f"{desktop}.desktop"
        try:
            info = DesktopAppInfo.new(entry)
        except Exception:
            info = None
        if info is not None and info.get_icon() is not None:
            names = info.get_icon().get_names() if hasattr(info.get_icon(), "get_names") else None
            if names:
                return names[0]
    return hinted(app)


def actions(item):
    raw = item.get("actions") or {}
    if isinstance(raw, dict) and "data" in raw and isinstance(raw["data"], dict):
        raw = raw["data"]
    if not isinstance(raw, dict):
        return []
    rows = []
    for key, label in raw.items():
        if isinstance(label, dict) and "data" in label:
            label = label["data"]
        name = str(label or "").strip()
        if not name or name.lower() == "default":
            continue
        if key == "default" and name.lower() == "show":
            name = "Open"
        rows.append({"id": str(key), "label": name})
    return rows


def load(kind):
    try:
        out = subprocess.check_output(["makoctl", kind, "-j"], text=True, stderr=subprocess.DEVNULL)
    except (OSError, subprocess.CalledProcessError):
        return []
    try:
        data = json.loads(out or "[]")
    except json.JSONDecodeError:
        return []
    if isinstance(data, dict):
        data = data.get("data", [])
    if not isinstance(data, list):
        return []
    rows = []
    for item in data:
        if not isinstance(item, dict):
            continue
        ident = item.get("id", "")
        if isinstance(ident, dict):
            ident = ident.get("data", "")
        app = pick(item, "app-name", "app_name") or "Desktop"
        desktop = pick(item, "desktop-entry", "desktop_entry")
        urgency = pick(item, "urgency") or "normal"
        rows.append(
            {
                "id": ident,
                "app": app,
                "summary": plain(pick(item, "summary")) or "Notification",
                "body": plain(pick(item, "body")),
                "icon": icon_name(desktop, pick(item, "app-icon", "app_icon"), app),
                "urgency": urgency if urgency in {"low", "normal", "high"} else "normal",
                "actions": actions(item),
            }
        )
    return rows


def silenced():
    try:
        out = subprocess.check_output(["makoctl", "mode"], text=True, stderr=subprocess.DEVNULL)
    except (OSError, subprocess.CalledProcessError):
        return False
    return "do-not-disturb" in out.split()


def main():
    active = load("list")
    history = load("history")
    notes = []
    for item in active:
        item["kind"] = "active"
        notes.append(item)
    for index, item in enumerate(history):
        item["kind"] = "history"
        item["restore"] = index == 0
        item["actions"] = []
        notes.append(item)
    print(json.dumps({"dnd": silenced(), "notes": notes}))


if __name__ == "__main__":
    main()
