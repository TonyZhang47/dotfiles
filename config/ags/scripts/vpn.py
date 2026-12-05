#!/usr/bin/env python3
"""WireGuard tunnels for the VPN popup. NetworkManager owns the connections."""

import json
import re
import subprocess
import sys
from pathlib import Path

HOME = Path.home()
PLACES = (HOME / "Downloads", HOME / "Documents", HOME / "Desktop")

# code -> name, latitude, longitude. UK is accepted as GB.
COUNTRIES = {
    "US": ("United States", 39.8, -98.6),
    "CA": ("Canada", 56.1, -106.3),
    "MX": ("Mexico", 23.6, -102.5),
    "BR": ("Brazil", -14.2, -51.9),
    "AR": ("Argentina", -38.4, -63.6),
    "CL": ("Chile", -35.7, -71.5),
    "GB": ("United Kingdom", 54.0, -2.5),
    "UK": ("United Kingdom", 54.0, -2.5),
    "IE": ("Ireland", 53.1, -8.0),
    "FR": ("France", 46.2, 2.2),
    "DE": ("Germany", 51.2, 10.4),
    "NL": ("Netherlands", 52.1, 5.3),
    "BE": ("Belgium", 50.5, 4.5),
    "LU": ("Luxembourg", 49.8, 6.1),
    "ES": ("Spain", 40.5, -3.7),
    "PT": ("Portugal", 39.4, -8.2),
    "IT": ("Italy", 41.9, 12.6),
    "CH": ("Switzerland", 46.8, 8.2),
    "AT": ("Austria", 47.5, 14.6),
    "SE": ("Sweden", 60.1, 18.6),
    "NO": ("Norway", 60.5, 8.5),
    "DK": ("Denmark", 56.3, 9.5),
    "FI": ("Finland", 61.9, 25.7),
    "PL": ("Poland", 51.9, 19.1),
    "CZ": ("Czechia", 49.8, 15.5),
    "HU": ("Hungary", 47.2, 19.5),
    "RO": ("Romania", 45.9, 24.9),
    "GR": ("Greece", 39.1, 21.8),
    "TR": ("Turkey", 39.0, 35.2),
    "UA": ("Ukraine", 48.4, 31.2),
    "AE": ("United Arab Emirates", 23.4, 53.8),
    "SA": ("Saudi Arabia", 23.9, 45.1),
    "IL": ("Israel", 31.0, 34.9),
    "IN": ("India", 20.6, 79.0),
    "JP": ("Japan", 36.2, 138.3),
    "KR": ("South Korea", 35.9, 127.8),
    "SG": ("Singapore", 1.4, 103.8),
    "HK": ("Hong Kong", 22.3, 114.2),
    "TW": ("Taiwan", 23.7, 121.0),
    "TH": ("Thailand", 15.9, 100.9),
    "VN": ("Vietnam", 14.1, 108.3),
    "ID": ("Indonesia", -0.8, 113.9),
    "MY": ("Malaysia", 4.2, 101.9),
    "PH": ("Philippines", 12.9, 121.8),
    "AU": ("Australia", -25.3, 133.8),
    "NZ": ("New Zealand", -40.9, 174.9),
    "ZA": ("South Africa", -30.6, 22.9),
}


def country(name):
    for part in re.split(r"[^A-Za-z]+", name):
        code = part.upper()
        if code in COUNTRIES:
            label, lat, lon = COUNTRIES[code]
            shown = "GB" if code == "UK" else code
            return {"code": shown, "country": label, "lat": lat, "lon": lon}
    return {"code": "", "country": "", "lat": 20.0, "lon": 0.0}


def place(name):
    row = {"name": name}
    row.update(country(name))
    return row


def run(args, timeout=25):
    try:
        out = subprocess.run(args, text=True, capture_output=True, timeout=timeout)
    except (OSError, subprocess.TimeoutExpired) as err:
        return False, str(err)
    if out.returncode != 0:
        text = (out.stderr or out.stdout or "failed").strip().splitlines()
        return False, text[0] if text else "failed"
    return True, ""


def connections():
    ok, text = run(["nmcli", "-t", "-f", "NAME,TYPE,ACTIVE", "connection", "show"], timeout=8)
    rows = []
    if not ok and not text:
        return rows
    raw = subprocess.run(
        ["nmcli", "-t", "-f", "NAME,TYPE,ACTIVE", "connection", "show"],
        text=True,
        capture_output=True,
        timeout=8,
    )
    for line in raw.stdout.splitlines():
        name, _, rest = line.partition(":")
        kind, _, active = rest.partition(":")
        if kind != "wireguard" or not name:
            continue
        row = place(name)
        row["active"] = active == "yes"
        rows.append(row)
    rows.sort(key=lambda item: (not item["active"], item["country"] or item["name"]))
    return rows


def others_down(keep):
    for item in connections():
        if item["active"] and item["name"] != keep:
            run(["nmcli", "connection", "down", item["name"]])


def is_wireguard(path):
    try:
        text = path.read_text(encoding="utf-8", errors="replace")
    except OSError:
        return False
    return "[Interface]" in text and "PrivateKey" in text


def files():
    found = []
    seen = set()
    for folder in PLACES:
        if not folder.is_dir():
            continue
        for path in sorted(folder.rglob("*.conf")):
            if len(path.relative_to(folder).parts) > 3:
                continue
            if path in seen or not is_wireguard(path):
                continue
            seen.add(path)
            row = place(path.stem)
            row["path"] = str(path)
            row["folder"] = path.parent.name
            found.append(row)
    return found


def emit(payload):
    print(json.dumps(payload))


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else "list"
    if cmd == "list":
        emit({"connections": connections(), "files": files()})
        return
    if cmd == "up":
        name = sys.argv[2]
        others_down(name)
        ok, err = run(["nmcli", "-w", "25", "connection", "up", name])
        emit({"ok": ok, "error": err})
        return
    if cmd == "down":
        name = sys.argv[2]
        ok, err = run(["nmcli", "connection", "down", name])
        emit({"ok": ok, "error": err})
        return
    if cmd == "import":
        path = Path(sys.argv[2])
        if not is_wireguard(path):
            emit({"ok": False, "error": "That file is not a WireGuard config."})
            return
        name = path.stem
        ok, err = run(["nmcli", "connection", "import", "type", "wireguard", "file", str(path)])
        if not ok and "already exists" not in err.lower():
            emit({"ok": False, "error": err})
            return
        run(["nmcli", "connection", "modify", name, "connection.autoconnect", "no"])
        others_down(name)
        ok, err = run(["nmcli", "-w", "25", "connection", "up", name])
        emit({"ok": ok, "error": err, "name": name})
        return
    emit({"ok": False, "error": "unknown command"})


if __name__ == "__main__":
    main()
