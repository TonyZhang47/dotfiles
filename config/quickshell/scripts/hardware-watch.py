#!/usr/bin/env python3
"""Notify when hardware goes above 60 C, or when a temperature climbs quickly."""
from __future__ import annotations

import os
import subprocess
import time
from collections import defaultdict, deque
from pathlib import Path

HOT_C = 60.0
HOT_CLEAR_C = 57.0
RISE_C = 8.0
RISE_WINDOW_S = 6.0
POLL_S = 2.0
RISE_COOLDOWN_S = 45.0
NOTIFY = Path.home() / ".config/quickshell/scripts/notify.sh"

FRIENDLY = {
    ("k10temp", "tctl"): "CPU",
    ("k10temp", "temp1"): "CPU",
    ("amdgpu", "edge"): "GPU",
    ("nvme", "composite"): "SSD",
    ("mt7925_phy0", "temp1"): "Wi-Fi",
    ("acpitz", "temp1"): "Chassis",
}


def read_text(path: Path) -> str:
    try:
        return path.read_text(encoding="utf-8").strip()
    except OSError:
        return ""


def sensor_name(chip: str, label: str, fallback: str) -> str:
    key = (chip.lower(), (label or fallback).lower())
    if key in FRIENDLY:
        return FRIENDLY[key]
    if label:
        return f"{chip} {label}"
    return f"{chip} {fallback}"


def read_sensors() -> dict[str, float]:
    found: dict[str, float] = {}
    hwmon = Path("/sys/class/hwmon")
    if not hwmon.is_dir():
        return found

    nvme_has_composite = False
    for chip_dir in sorted(hwmon.iterdir()):
        chip = read_text(chip_dir / "name") or chip_dir.name
        if chip == "nvme":
            for label_path in chip_dir.glob("temp*_label"):
                if read_text(label_path).lower() == "composite":
                    nvme_has_composite = True
                    break

        for input_path in sorted(chip_dir.glob("temp*_input")):
            raw = read_text(input_path)
            if not raw:
                continue
            try:
                temp_c = int(raw) / 1000.0
            except ValueError:
                continue
            if temp_c < 10.0 or temp_c > 125.0:
                continue

            stem = input_path.name[: -len("_input")]
            label = read_text(chip_dir / f"{stem}_label")
            if chip == "nvme" and nvme_has_composite and label.lower() != "composite":
                continue
            # Some ASUS boards expose a stuck 20 C ACPI zone that is not a real sensor.
            if chip == "acpitz" and stem == "temp2" and temp_c <= 25.0:
                continue

            name = sensor_name(chip, label, stem)
            # Keep the hottest reading if two inputs map to the same name.
            prev = found.get(name)
            if prev is None or temp_c > prev:
                found[name] = temp_c
    return found


def notify(summary: str, body: str) -> None:
    if not NOTIFY.is_file():
        return
    subprocess.run(
        [str(NOTIFY), "Hardware", summary, body],
        check=False,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


def watch() -> None:
    history: dict[str, deque[tuple[float, float]]] = defaultdict(lambda: deque())
    hot: dict[str, bool] = {}
    last_rise: dict[str, float] = {}

    while True:
        now = time.monotonic()
        readings = read_sensors()
        for name, temp_c in readings.items():
            samples = history[name]
            samples.append((now, temp_c))
            while samples and now - samples[0][0] > RISE_WINDOW_S:
                samples.popleft()

            if temp_c > HOT_C:
                if not hot.get(name):
                    notify(
                        f"{name} is {temp_c:.0f}°C",
                        f"{name} went above {HOT_C:.0f}°C.",
                    )
                hot[name] = True
            elif temp_c <= HOT_CLEAR_C:
                hot[name] = False

            if len(samples) >= 2:
                oldest_temp = samples[0][1]
                rise = temp_c - oldest_temp
                elapsed = now - samples[0][0]
                last = last_rise.get(name, 0.0)
                if (
                    rise >= RISE_C
                    and elapsed <= RISE_WINDOW_S
                    and now - last >= RISE_COOLDOWN_S
                ):
                    notify(
                        f"{name} is rising quickly",
                        f"{name} climbed {rise:.0f}°C in {elapsed:.0f}s, now {temp_c:.0f}°C.",
                    )
                    last_rise[name] = now

        time.sleep(POLL_S)


def main() -> int:
    if os.environ.get("HARDWARE_WATCH_LIST") == "1":
        for name, temp_c in sorted(read_sensors().items()):
            print(f"{name}: {temp_c:.1f}°C")
        return 0
    watch()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
