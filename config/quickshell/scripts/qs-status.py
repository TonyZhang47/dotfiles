#!/usr/bin/env python3
"""One-shot dashboard snapshot for the Quickshell control center."""
from __future__ import annotations

import json
import os
import subprocess
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parent


def run(args, timeout=4) -> str:
    try:
        return subprocess.run(
            args,
            text=True,
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            timeout=timeout,
            check=False,
        ).stdout.strip()
    except (OSError, subprocess.TimeoutExpired):
        return ""


def script(name: str, *args: str) -> str:
    path = SCRIPTS / name
    if path.suffix == ".py":
        return run(["python3", str(path), *args])
    return run(["bash", str(path), *args])


def num(text: str, fallback=0):
    try:
        return int(float(str(text).strip().split()[0].replace("%", "")))
    except (TypeError, ValueError):
        return fallback


def main() -> None:
    volume_raw = run(["bash", "-c", "pactl get-sink-volume @DEFAULT_SINK@ | awk '{print $5}' | sed 's/%//'"])
    brightness_raw = run(
        ["bash", "-c", "echo $(( $(brightnessctl get) * 100 / $(brightnessctl max) ))"]
    )
    battery_raw = run(["bash", "-c", "cat /sys/class/power_supply/BAT*/capacity 2>/dev/null | head -n 1"])
    cover = run(["playerctl", "metadata", "--format", "{{mpris:artUrl}}"])
    if cover.startswith("file://"):
        cover = cover[7:]
    payload = {
        "uptime": json.loads(script("panel-uptime.sh") or '{"hours":0,"mins":0}'),
        "volume": num(volume_raw),
        "brightness": num(brightness_raw),
        "idle": script("get-hypridle-status.sh") == "true",
        "warm": script("get-warm-light.sh") == "true",
        "battery": num(script("get-battery.sh") or battery_raw),
        "timeLeft": script("get-time-left.sh") or "",
        "temp": num(script("get-temperature.sh")),
        "home": num(script("get-disk.sh", "/home")),
        "homeDetail": script("get-disk-detail.sh", "/home"),
        "cpu": num(script("get-cpu.sh")),
        "memory": num(script("get-memory.sh")),
        "disk": num(script("get-disk.sh", "/")),
        "seek": num(script("get-music-seek.sh")),
        "bluetooth": script("get-bluetooth-status.sh") or "󰂯",
        "wifi": script("get-network-strength.sh") or "󰤨",
        "volumeIcon": script("get-volume-icons.sh") or "󰕾",
        "music": run(["playerctl", "metadata", "--format", "{{ title }}"]) or "",
        "artist": run(["playerctl", "metadata", "--format", "{{ artist }}"]) or "",
        "cover": cover,
        "status": run(["playerctl", "status"]) or "Stopped",
        "weather": json.loads(script("panel-weather.py") or "{}"),
    }
    print(json.dumps(payload))


if __name__ == "__main__":
    main()
