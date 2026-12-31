#!/usr/bin/env python3
"""Live readings for the desktop stats overlay. One JSON line every 2 seconds."""
import json
import subprocess
import time
from pathlib import Path

POLL_S = 2.0
NV_BUSY_S = 4.0
NV_IDLE_S = 20.0  # long enough for an idle NVIDIA GPU to go back to sleep
HOT_C = 90


def read(path):
    try:
        return Path(path).read_text().strip()
    except OSError:
        return ""


def num(path):
    return to_num(read(path))


def to_num(text):
    try:
        return float(text)
    except ValueError:
        return None


def fmt(value, unit, digits=0):
    return "--" if value is None else f"{value:.{digits}f}{unit}"


def duration(hours):
    minutes = round(hours * 60)
    if minutes >= 100 * 60:
        return "--"
    return f"{minutes // 60}h{minutes % 60:02d}m" if minutes >= 60 else f"{minutes}m"


def row(label, kind, a="", b="", c="", wide="", warn=False, hot=False):
    return {"label": label, "kind": kind, "a": a, "b": b, "c": c,
            "wide": wide, "warn": warn, "hot": hot}


def hw_row(label, kind, load, temp, watts=None):
    return row(label, kind, fmt(load, "%"), fmt(temp, "°C"),
               "" if watts is None else fmt(watts, "W"),
               hot=temp is not None and temp >= HOT_C)


class Sensors:
    def __init__(self):
        self.chips = {read(h / "name"): h for h in Path("/sys/class/hwmon").glob("*")}
        self.gpus = {}
        for dev in Path("/sys/bus/pci/devices").glob("*"):
            if read(dev / "class").startswith("0x03"):
                self.gpus[read(dev / "vendor")] = dev
        self.cpu_prev = self.cpu_times()
        self.nv_rows, self.nv_next = [], 0.0
        self.rate, self.status = None, ""
        try:
            (Path.home() / ".local/state/rice").mkdir(parents=True, exist_ok=True)  # saved box position
        except OSError:
            pass

    def temp(self, chip):
        path = self.chips.get(chip)
        value = num(path / "temp1_input") if path else None
        return None if value is None else value / 1000

    @staticmethod
    def cpu_times():
        vals = [int(v) for v in read("/proc/stat").splitlines()[0].split()[1:9]]
        return sum(vals), vals[3] + vals[4]

    def cpu(self):
        total, idle = self.cpu_times()
        d_total, d_idle = total - self.cpu_prev[0], idle - self.cpu_prev[1]
        self.cpu_prev = (total, idle)
        load = 100 * (1 - d_idle / d_total) if d_total > 0 else 0
        temp = next((t for t in map(self.temp, ("k10temp", "zenpower", "coretemp")) if t is not None), None)
        return hw_row("CPU", "cpu", load, temp)

    def nvidia(self):
        dev = self.gpus.get("0x10de")
        if dev is None:
            return []
        # Asking a sleeping GPU for readings would wake it.
        if read(dev / "power/runtime_status") not in ("active", "unsupported"):
            self.nv_rows, self.nv_next = [], 0.0
            return [row("NVIDIA", "gpu", wide="asleep")]
        now = time.monotonic()
        if now >= self.nv_next:
            self.nv_next = now + NV_IDLE_S
            try:
                out = subprocess.run(
                    ["nvidia-smi", "--format=csv,noheader,nounits",
                     "--query-gpu=utilization.gpu,temperature.gpu,power.draw,memory.used"],
                    capture_output=True, text=True, timeout=4, check=True).stdout
                load, temp, watts, mem = [to_num(v) for v in out.splitlines()[0].split(",")]
            except (OSError, subprocess.SubprocessError, ValueError, IndexError):
                self.nv_rows = [row("NVIDIA", "gpu", wide="awake")]
                return self.nv_rows
            self.nv_rows = [hw_row("NVIDIA", "gpu", load, temp, watts)]
            if mem is not None:
                self.nv_rows.append(row("VRAM", "vram", wide=f"{mem / 1024:.1f} GiB"))
            if load and load > 5:
                self.nv_next = now + NV_BUSY_S
        return self.nv_rows

    def ram(self):
        info = {}
        for line in read("/proc/meminfo").splitlines():
            key, _, rest = line.partition(":")
            info[key] = int(rest.split()[0])
        used = (info["MemTotal"] - info["MemAvailable"]) / 1048576
        return row("RAM", "ram", wide=f"{used:.1f} GiB")

    def battery(self):
        bat, plugged = None, False
        for node in sorted(Path("/sys/class/power_supply").glob("*")):
            if read(node / "scope") == "Device":
                continue
            kind = read(node / "type")
            if kind == "Mains" and read(node / "online") == "1":
                plugged = True
            elif kind == "Battery" and bat is None:
                bat = node
        if bat is None:
            return []
        cap, status = num(bat / "capacity"), read(bat / "status")
        now, full, design = (num(bat / f"charge_{k}") for k in ("now", "full", "full_design"))
        current, volts = num(bat / "current_now"), num(bat / "voltage_now")
        if current is not None and volts is not None:
            current = abs(current)
            watts = current * volts / 1e12
        else:
            # Many laptops report energy and power instead of charge and current.
            now, full, design = (num(bat / f"energy_{k}") for k in ("now", "full", "full_design"))
            current = num(bat / "power_now")
            if current is None:
                return [row("BATT", "batt", fmt(cap, "%"))]
            current = abs(current)
            watts = current / 1e6
        if status != self.status or self.rate is None:
            self.rate, self.status = current, status
        else:
            self.rate += 0.1 * (current - self.rate)  # smooth the time estimate

        limit = num(bat / "charge_control_end_threshold") or 100
        draining = False
        if status == "Discharging":
            power = f"-{watts:.1f}W"
            left = duration(now / self.rate) + " left" if now is not None and self.rate > 0 else ""
            draining = plugged and watts >= 1
            state = "Draining on charger" if draining else ("Plugged in" if plugged else "On battery")
        elif status == "Charging":
            power = f"+{watts:.1f}W"
            target = (full or 0) * limit / 100
            left = ""
            if now is not None and self.rate > 0 and target > now:
                left = f"{duration((target - now) / self.rate)} to {limit:.0f}%"
            state = "Charging"
        else:
            power, left = "", ""
            state = "Plugged in" if plugged else (status or "--")

        low = cap is not None and cap <= 20 and status == "Discharging"
        rows = [row("BATT", "batt", fmt(cap, "%"), power, warn=low),
                row("", "batt", wide=state, warn=draining)]
        if left:
            rows.append(row("TIME", "batt", wide=left))
        if full and design:
            rows.append(row("HEALTH", "batt", fmt(min(100, 100 * full / design), "%")))
        return rows

    def rows(self):
        rows = list(self.nvidia())  # copy, nvidia() returns its cached list
        amd = self.gpus.get("0x1002")
        if amd is not None:
            rows.append(hw_row("RADEON", "gpu", num(amd / "gpu_busy_percent"), self.temp("amdgpu")))
        return rows + [self.cpu(), self.ram()] + self.battery()


def main():
    sensors = Sensors()
    time.sleep(0.2)
    while True:
        print(json.dumps(sensors.rows()), flush=True)
        time.sleep(POLL_S)


if __name__ == "__main__":
    try:
        main()
    except (BrokenPipeError, KeyboardInterrupt):
        pass
