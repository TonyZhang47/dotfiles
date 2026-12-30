#!/usr/bin/env python3
"""Notify about boot space, updates, failed services, dGPU wake, and Wi-Fi drops."""
from __future__ import annotations

import os
import shutil
import subprocess
import threading
import time
from pathlib import Path

NOTIFY = Path.home() / ".config/quickshell/scripts/notify.sh"
POLL_S = 2.0
BOOT_WARN = 85
BOOT_CRIT = 95
BOOT_CLEAR = 82
DGPU_AWAKE_S = 180.0
WIFI_DROP_S = 3.0
UPDATE_EVERY_S = 6 * 60 * 60
UPDATE_FIRST_S = 15.0
SKIP_FAILED = ("systemd-pcrlogin@",)


def notify(app: str, summary: str, body: str) -> None:
    if not NOTIFY.is_file():
        return
    subprocess.run(
        [str(NOTIFY), app, summary, body],
        check=False,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


def read_text(path: Path) -> str:
    try:
        return path.read_text(encoding="utf-8").strip()
    except OSError:
        return ""


def boot_percent() -> int | None:
    try:
        usage = shutil.disk_usage("/boot")
    except OSError:
        return None
    if usage.total <= 0:
        return None
    return int(round(usage.used * 100 / usage.total))


def on_battery() -> bool:
    found = False
    for supply in Path("/sys/class/power_supply").glob("*"):
        if read_text(supply / "type") != "Mains":
            continue
        found = True
        if read_text(supply / "online") == "1":
            return False
    return found


def nvidia_runtime() -> str:
    devices = Path("/sys/bus/pci/devices")
    if not devices.is_dir():
        return ""
    for device in devices.iterdir():
        if read_text(device / "vendor") != "0x10de":
            continue
        klass = read_text(device / "class")
        if not klass.startswith("0x03"):
            continue
        return read_text(device / "power" / "runtime_status")
    return ""


def wifi_state() -> tuple[str, str]:
    """Return (radio, device_state). radio is enabled/disabled/unknown."""
    radio = "unknown"
    try:
        result = subprocess.run(
            ["nmcli", "-t", "-f", "WIFI", "g"],
            check=False,
            capture_output=True,
            text=True,
            timeout=4,
        )
        radio = (result.stdout or "").strip() or "unknown"
    except (OSError, subprocess.TimeoutExpired):
        pass

    state = "unknown"
    try:
        result = subprocess.run(
            ["nmcli", "-t", "-f", "DEVICE,TYPE,STATE", "device"],
            check=False,
            capture_output=True,
            text=True,
            timeout=4,
        )
    except (OSError, subprocess.TimeoutExpired):
        return radio, state

    for line in result.stdout.splitlines():
        parts = line.split(":")
        if len(parts) < 3:
            continue
        _device, kind, dev_state = parts[0], parts[1], parts[2]
        if kind == "wifi":
            state = dev_state
            break
    return radio, state


def failed_units() -> set[str]:
    found: set[str] = set()
    for extra in ([], ["--user"]):
        try:
            result = subprocess.run(
                ["systemctl", *extra, "--failed", "--no-legend", "--plain", "--no-pager"],
                check=False,
                capture_output=True,
                text=True,
                timeout=6,
            )
        except (OSError, subprocess.TimeoutExpired):
            continue
        for line in result.stdout.splitlines():
            name = line.split()[0] if line.split() else ""
            if not name or name.startswith(SKIP_FAILED):
                continue
            prefix = "user " if extra else ""
            found.add(prefix + name)
    return found


def reboot_needed() -> bool:
    running = os.uname().release
    return not Path(f"/usr/lib/modules/{running}").is_dir()


def pending_updates() -> list[str] | None:
    try:
        result = subprocess.run(
            ["checkupdates"],
            check=False,
            capture_output=True,
            text=True,
            timeout=90,
        )
    except (OSError, subprocess.TimeoutExpired):
        return None
    if result.returncode == 2:
        return []
    if result.returncode != 0:
        return None
    return [line.split()[0] for line in result.stdout.splitlines() if line.strip()]


def update_body(packages: list[str]) -> str:
    count = len(packages)
    shown = ", ".join(packages[:4])
    extra = count - 4
    if extra > 0:
        shown = f"{shown}, and {extra} more"
    noun = "package" if count == 1 else "packages"
    return f"{count} {noun} waiting: {shown}."


class Watch:
    def __init__(self) -> None:
        self.boot_level = ""
        self.failed_seen: set[str] | None = None
        self.reboot_notified = False
        self.last_update_names: tuple[str, ...] | None = None
        self.next_update_at = time.monotonic() + UPDATE_FIRST_S
        self.update_lock = threading.Lock()
        self.update_thread: threading.Thread | None = None
        self.dgpu_awake_since: float | None = None
        self.dgpu_notified = False
        self.wifi_connected: bool | None = None
        self.wifi_drop_since: float | None = None
        self.wifi_drop_notified = False

    def check_boot(self) -> None:
        used = boot_percent()
        if used is None:
            return
        if used >= BOOT_CRIT:
            if self.boot_level != "crit":
                notify("Disk", "/boot is almost full", f"/boot is {used}% full. Kernel updates can fail.")
            self.boot_level = "crit"
        elif used >= BOOT_WARN:
            if self.boot_level not in {"warn", "crit"}:
                notify("Disk", "/boot is getting full", f"/boot is {used}% full.")
            self.boot_level = "warn"
        elif used <= BOOT_CLEAR:
            self.boot_level = ""

    def check_failed(self) -> None:
        current = failed_units()
        if self.failed_seen is None:
            self.failed_seen = set(current)
            for name in sorted(current):
                notify("System", "Service failed", name)
            return
        for name in sorted(current - self.failed_seen):
            notify("System", "Service failed", name)
        self.failed_seen = current

    def check_reboot(self) -> None:
        needed = reboot_needed()
        if needed and not self.reboot_notified:
            notify(
                "Updates",
                "Reboot required",
                f"The running kernel {os.uname().release} is no longer installed.",
            )
            self.reboot_notified = True
        elif not needed:
            self.reboot_notified = False

    def _run_updates(self) -> None:
        packages = pending_updates()
        if packages is None:
            return
        names = tuple(packages)
        with self.update_lock:
            previous = self.last_update_names
            self.last_update_names = names
        if names and names != previous:
            notify("Updates", "Updates available", update_body(packages))

    def check_updates(self, now: float) -> None:
        if self.update_thread is not None and self.update_thread.is_alive():
            return
        if now < self.next_update_at:
            return
        self.next_update_at = now + UPDATE_EVERY_S
        self.update_thread = threading.Thread(target=self._run_updates, daemon=True)
        self.update_thread.start()

    def check_dgpu(self, now: float) -> None:
        awake = on_battery() and nvidia_runtime() == "active"
        if not awake:
            self.dgpu_awake_since = None
            self.dgpu_notified = False
            return
        if self.dgpu_awake_since is None:
            self.dgpu_awake_since = now
            return
        if not self.dgpu_notified and now - self.dgpu_awake_since >= DGPU_AWAKE_S:
            notify(
                "Power",
                "NVIDIA GPU is awake",
                "The discrete GPU has stayed active on battery for 3 minutes.",
            )
            self.dgpu_notified = True

    def check_wifi(self, now: float) -> None:
        radio, state = wifi_state()
        connected = state == "connected"
        if self.wifi_connected is None:
            self.wifi_connected = connected
            return
        if connected:
            self.wifi_connected = True
            self.wifi_drop_since = None
            self.wifi_drop_notified = False
            return
        if self.wifi_connected and radio == "enabled":
            if self.wifi_drop_since is None:
                self.wifi_drop_since = now
            elif not self.wifi_drop_notified and now - self.wifi_drop_since >= WIFI_DROP_S:
                notify("Wi-Fi", "Wi-Fi disconnected", "The wireless connection dropped.")
                self.wifi_drop_notified = True
                self.wifi_connected = False
        else:
            self.wifi_connected = connected
            self.wifi_drop_since = None

    def tick(self) -> None:
        now = time.monotonic()
        self.check_boot()
        self.check_failed()
        self.check_reboot()
        self.check_dgpu(now)
        self.check_wifi(now)
        self.check_updates(now)


def status() -> int:
    used = boot_percent()
    radio, state = wifi_state()
    packages = pending_updates()
    print(f"boot={used}%")
    print(f"on_battery={on_battery()}")
    print(f"nvidia={nvidia_runtime() or 'missing'}")
    print(f"wifi_radio={radio} wifi_state={state}")
    print(f"reboot_needed={reboot_needed()}")
    print(f"failed={sorted(failed_units())}")
    if packages is None:
        print("updates=error")
    else:
        print(f"updates={len(packages)}")
    return 0


def main() -> int:
    if os.environ.get("SYSTEM_WATCH_STATUS") == "1":
        return status()
    watch = Watch()
    while True:
        watch.tick()
        time.sleep(POLL_S)


if __name__ == "__main__":
    raise SystemExit(main())
