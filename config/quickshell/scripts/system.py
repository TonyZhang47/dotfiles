#!/usr/bin/env python3
"""Live system pages for the settings window: network, sound, power, about."""

import json
import os
import shutil
import socket
import subprocess
import sys
import time
from pathlib import Path

HOME = Path.home()
IDLE_FULL = HOME / ".config/hypr/hypridle.conf"
LOCK = HOME / ".config/quickshell/scripts/lock.sh"


def run(args, timeout=12):
    try:
        return subprocess.run(
            args,
            text=True,
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            timeout=timeout,
            check=False,
        ).stdout
    except (OSError, subprocess.TimeoutExpired):
        return ""


def emit(payload):
    print(json.dumps(payload), flush=True)


def wifi_saved():
    names = set()
    for line in run(["nmcli", "-t", "-f", "NAME,TYPE", "connection", "show"]).splitlines():
        name, _, kind = line.partition(":")
        if kind == "802-11-wireless" and name:
            names.add(name)
    return names


def wifi_list():
    saved = wifi_saved()
    best = {}
    for line in run(["nmcli", "-t", "-f", "IN-USE,SIGNAL,SECURITY,SSID", "device", "wifi", "list"]).splitlines():
        parts = line.split(":", 3)
        if len(parts) < 4:
            continue
        used, signal, security, ssid = parts
        ssid = ssid.strip()
        if not ssid:
            continue
        try:
            strength = int(signal)
        except ValueError:
            strength = 0
        current = {
            "ssid": ssid,
            "signal": strength,
            "security": security,
            "active": used == "*",
            "saved": ssid in saved,
        }
        have = best.get(ssid)
        if have is None or current["active"] or current["signal"] > have["signal"]:
            best[ssid] = current
    nets = list(best.values())
    nets.sort(key=lambda item: (not item["active"], -item["signal"], item["ssid"].lower()))
    return nets[:16]


def ethernet():
    for line in run(["nmcli", "-t", "-f", "TYPE,STATE,CONNECTION", "device"]).splitlines():
        kind, state, name = (line.split(":", 2) + ["", ""])[:3]
        if kind == "ethernet" and state == "connected":
            return name or "Ethernet"
    return ""


def wifi_on():
    return run(["nmcli", "-t", "-f", "WIFI", "general"]).strip() == "enabled"


def bluetooth_on():
    return "yes" in run(["bluetoothctl", "show"]).split("Powered:", 1)[-1][:8]


def bluetooth_devices():
    connected = set()
    paired = set()
    for line in run(["bluetoothctl", "devices", "Connected"]).splitlines():
        parts = line.split()
        if len(parts) >= 2:
            connected.add(parts[1])
    for line in run(["bluetoothctl", "devices", "Paired"]).splitlines():
        parts = line.split()
        if len(parts) >= 2:
            paired.add(parts[1])
    devices = []
    for line in run(["bluetoothctl", "devices"]).splitlines():
        parts = line.split(maxsplit=2)
        if len(parts) < 2 or parts[0] != "Device":
            continue
        mac = parts[1]
        devices.append(
            {
                "mac": mac,
                "name": parts[2] if len(parts) > 2 else mac,
                "connected": mac in connected,
                "paired": mac in paired or mac in connected,
            }
        )
    devices.sort(key=lambda item: (not item["connected"], not item["paired"], item["name"].lower()))
    return devices


def volume_of(target):
    text = run(["wpctl", "get-volume", target])
    level = 0
    parts = text.split()
    if len(parts) >= 2:
        try:
            level = int(round(float(parts[1]) * 100))
        except ValueError:
            level = 0
    return max(0, min(100, level)), "MUTED" in text


def node_name(target):
    for line in run(["wpctl", "inspect", target]).splitlines():
        if "node.description" in line and "=" in line:
            return line.split("=", 1)[1].strip().strip('"')
    return ""


def brightness_text():
    return run(["brightnessctl", "-d", "amdgpu_bl1", "-m"]) or run(["brightnessctl", "-m"])


def brightness():
    part = brightness_text().split(",")
    if len(part) >= 4 and part[3].endswith("%"):
        try:
            return int(part[3][:-1])
        except ValueError:
            return 0
    return 0


def read_int(path):
    try:
        return int(path.read_text(encoding="utf-8").strip())
    except (OSError, ValueError):
        return 0


def battery():
    root = Path("/sys/class/power_supply")
    cap = 0
    status = ""
    remaining = ""
    if root.is_dir():
        for node in root.iterdir():
            cap_file = node / "capacity"
            if not cap_file.is_file() or not (node / "type").is_file():
                continue
            kind = (node / "type").read_text(encoding="utf-8", errors="replace").strip()
            if kind != "Battery":
                continue
            cap = read_int(cap_file)
            status_file = node / "status"
            if status_file.is_file():
                status = status_file.read_text(encoding="utf-8").strip()
            energy = read_int(node / "energy_now") or read_int(node / "charge_now")
            full = read_int(node / "energy_full") or read_int(node / "charge_full")
            power = read_int(node / "power_now") or abs(read_int(node / "current_now"))
            hours = 0.0
            label = ""
            if power > 0 and status == "Discharging":
                hours = energy / power
                label = "empty"
            elif power > 0 and status == "Charging" and full > energy:
                hours = (full - energy) / power
                label = "full"
            if hours > 0:
                whole = int(hours)
                minutes = int(round((hours - whole) * 60))
                if minutes == 60:
                    whole += 1
                    minutes = 0
                remaining = f"{whole} h {minutes} min to {label}"
            break
    return cap, status, remaining


def idle_on():
    text = run(["pgrep", "-a", "-x", "hypridle"])
    return str(IDLE_FULL) in text


def dnd_on():
    return "do-not-disturb" in run(["makoctl", "mode"]).split()


def clock():
    ntp = run(["timedatectl", "show", "-p", "NTP", "--value"]).strip() == "yes"
    zone = run(["timedatectl", "show", "-p", "Timezone", "--value"]).strip()
    now = run(["date", "+%a %b %-d  %H:%M"]).strip()
    return now, zone, ntp


def profile():
    path = Path("/sys/firmware/acpi/platform_profile")
    choices = Path("/sys/firmware/acpi/platform_profile_choices")
    current = path.read_text().strip() if path.is_file() else ""
    options = choices.read_text().split() if choices.is_file() else []
    return current, options


def about():
    mem_total = mem_avail = 0
    try:
        for line in Path("/proc/meminfo").read_text().splitlines():
            if line.startswith("MemTotal:"):
                mem_total = int(line.split()[1])
            elif line.startswith("MemAvailable:"):
                mem_avail = int(line.split()[1])
    except (OSError, ValueError):
        pass
    used = max(0, mem_total - mem_avail)
    mem = f"{used / 1024 / 1024:.1f} / {mem_total / 1024 / 1024:.1f} GiB" if mem_total else ""
    try:
        usage = shutil.disk_usage(HOME)
        disk = f"{(usage.used) / 1024**3:.0f} / {usage.total / 1024**3:.0f} GiB"
    except OSError:
        disk = ""
    try:
        seconds = int(float(Path("/proc/uptime").read_text().split()[0]))
    except (OSError, ValueError):
        seconds = 0
    hours, mins = seconds // 3600, (seconds % 3600) // 60
    cpu = ""
    try:
        for line in Path("/proc/cpuinfo").read_text().splitlines():
            if line.startswith("model name"):
                cpu = line.split(":", 1)[1].strip()
                break
    except OSError:
        pass
    os_name = "Linux"
    os_release = Path("/etc/os-release")
    if os_release.is_file():
        for line in os_release.read_text().splitlines():
            if line.startswith("PRETTY_NAME="):
                os_name = line.split("=", 1)[1].strip().strip('"')
                break
    hypr = run(["hyprctl", "version"]).split()
    desktop = f"{hypr[0]} {hypr[1]}" if len(hypr) >= 2 else "Hyprland"
    now, zone, ntp = clock()
    cap, status, remaining = battery()
    mode, choices = profile()
    vol, muted = volume_of("@DEFAULT_AUDIO_SINK@")
    mic, mic_muted = volume_of("@DEFAULT_AUDIO_SOURCE@")
    return {
        "wifi_on": wifi_on(),
        "ethernet": ethernet(),
        "wifi": wifi_list(),
        "bt_on": bluetooth_on(),
        "bt": bluetooth_devices(),
        "volume": vol,
        "muted": muted,
        "mic": mic,
        "mic_muted": mic_muted,
        "sink": node_name("@DEFAULT_AUDIO_SINK@"),
        "source": node_name("@DEFAULT_AUDIO_SOURCE@"),
        "brightness": brightness(),
        "battery": cap,
        "battery_status": status,
        "time_left": remaining,
        "profile": mode,
        "profiles": choices,
        "idle": idle_on(),
        "dnd": dnd_on(),
        "now": now,
        "timezone": zone,
        "ntp": ntp,
        "host": socket.gethostname(),
        "user": os.environ.get("USER") or HOME.name,
        "os": os_name,
        "kernel": os.uname().release,
        "cpu": cpu,
        "mem": mem,
        "disk": disk,
        "uptime": f"{hours} h {mins} min",
        "desktop": desktop,
    }


def wifi_connect(ssid, password):
    if any(item["ssid"] == ssid and "802.1X" in item["security"] and not item["saved"] for item in wifi_list()):
        subprocess.Popen(["nm-connection-editor"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        emit({"editor": True})
        return
    saved = ssid in wifi_saved()
    if saved or not password:
        if saved:
            result = run(["nmcli", "-w", "20", "connection", "up", ssid], timeout=25)
            if "successfully" in result.lower():
                emit({"ok": True})
                return
        security = ""
        for item in wifi_list():
            if item["ssid"] == ssid:
                security = item["security"]
                break
        locked = bool(security) and security not in {"--", "OWE"}
        if locked and not password:
            emit({"need_password": True})
            return
        if not locked:
            result = run(["nmcli", "-w", "20", "device", "wifi", "connect", ssid], timeout=25)
            emit({"ok": "successfully" in result.lower()})
            return
    result = run(["nmcli", "-w", "20", "device", "wifi", "connect", ssid, "password", password], timeout=25)
    emit({"ok": "successfully" in result.lower()})


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else "snapshot"
    arg = sys.argv[2:] 
    if cmd == "snapshot":
        emit(about())
        return
    if cmd == "wifi" and arg[:1] == ["on"]:
        run(["nmcli", "radio", "wifi", "on"])
        return
    if cmd == "wifi" and arg[:1] == ["off"]:
        run(["nmcli", "radio", "wifi", "off"])
        return
    if cmd == "wifi" and arg[:1] == ["rescan"]:
        run(["nmcli", "device", "wifi", "rescan"], timeout=8)
        time.sleep(1.2)
        return
    if cmd == "wifi" and arg[:1] == ["disconnect"]:
        for line in run(["nmcli", "-t", "-f", "NAME,TYPE", "connection", "show", "--active"]).splitlines():
            name, _, kind = line.partition(":")
            if kind == "802-11-wireless" and name:
                run(["nmcli", "connection", "down", name])
        return
    if cmd == "wifi" and len(arg) >= 2 and arg[0] == "connect":
        wifi_connect(arg[1], arg[2] if len(arg) > 2 else "")
        return
    if cmd == "bt" and arg[:1] == ["on"]:
        run(["rfkill", "unblock", "bluetooth"])
        run(["bluetoothctl", "power", "on"])
        return
    if cmd == "bt" and arg[:1] == ["off"]:
        run(["bluetoothctl", "power", "off"])
        return
    if cmd == "bt" and arg[:1] == ["scan"]:
        subprocess.Popen(
            ["bluetoothctl", "--timeout", "8", "scan", "on"],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        return
    if cmd == "bt" and len(arg) >= 2 and arg[0] == "toggle":
        mac = arg[1]
        connected = any(item["mac"] == mac and item["connected"] for item in bluetooth_devices())
        if connected:
            run(["bluetoothctl", "disconnect", mac], timeout=15)
        else:
            run(["bluetoothctl", "trust", mac])
            run(["bluetoothctl", "connect", mac], timeout=15)
        return
    if cmd == "audio" and len(arg) >= 2 and arg[0] == "volume":
        run(["wpctl", "set-volume", "-l", "1", "@DEFAULT_AUDIO_SINK@", f"{max(0, min(100, int(float(arg[1]))))}%"])
        return
    if cmd == "audio" and arg[:1] == ["mute"]:
        run(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"])
        return
    if cmd == "audio" and len(arg) >= 2 and arg[0] == "mic":
        run(["wpctl", "set-volume", "-l", "1", "@DEFAULT_AUDIO_SOURCE@", f"{max(0, min(100, int(float(arg[1]))))}%"])
        return
    if cmd == "audio" and arg[:1] == ["mic-mute"]:
        run(["wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", "toggle"])
        return
    if cmd == "brightness" and arg:
        level = max(1, min(100, int(float(arg[0]))))
        run(["brightnessctl", "-d", "amdgpu_bl1", "set", f"{level}%"])
        return
    if cmd == "idle" and arg[:1] == ["toggle"]:
        run(["bash", str(HOME / ".config/quickshell/scripts/toggle-idle.sh")])
        return
    if cmd == "dnd" and arg[:1] == ["toggle"]:
        run(["makoctl", "mode", "-t", "do-not-disturb"])
        return
    if cmd == "ntp" and arg[:1] == ["toggle"]:
        enable = "false" if clock()[2] else "true"
        run(["timedatectl", "set-ntp", enable], timeout=8)
        return
    if cmd == "lock":
        subprocess.Popen(["bash", str(LOCK)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return
    if cmd == "suspend":
        subprocess.Popen(["systemctl", "suspend"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return
    if cmd == "mixer":
        subprocess.Popen(["pavucontrol"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return
    raise SystemExit("unknown command")


if __name__ == "__main__":
    main()
