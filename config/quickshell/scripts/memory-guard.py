#!/usr/bin/env python3
"""Kill the largest user hog before RAM exhaustion freezes the desktop."""
from __future__ import annotations

import os
import signal
import subprocess
import sys
import time
from collections import defaultdict
from pathlib import Path

POLL_S = 0.5
SOFT_AVAIL_KB = 4 * 1024 * 1024
HARD_AVAIL_KB = 2560 * 1024
CRIT_AVAIL_KB = 1536 * 1024
SWAP_USED_RATIO = 0.70
KILL_COOLDOWN_S = 1.5
NOTIFY_COOLDOWN_S = 30.0
NOTIFY = Path.home() / ".config/quickshell/scripts/notify.sh"

PROTECTED_COMMS = {
    "Hyprland",
    "systemd",
    "(sd-pam)",
    "dbus-broker",
    "dbus-daemon",
    "pipewire",
    "pipewire-pulse",
    "wireplumber",
    "qs",
    "quickshell",
    "mako",
    "hyprpolkitagent",
    "Xwayland",
    "xdg-desktop-portal",
    "xdg-desktop-por",
    "xdg-document-portal",
    "memory-guard.py",
}


def read_meminfo() -> dict[str, int]:
    values: dict[str, int] = {}
    with open("/proc/meminfo", encoding="utf-8") as fh:
        for line in fh:
            key, raw = line.split(":", 1)
            values[key] = int(raw.strip().split()[0])
    return values


def notify(summary: str, body: str) -> None:
    if not NOTIFY.is_file():
        return
    subprocess.run(
        [str(NOTIFY), "Memory", summary, body],
        check=False,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


def proc_comm(pid: int) -> str:
    try:
        return Path(f"/proc/{pid}/comm").read_text(encoding="utf-8").strip()
    except OSError:
        return ""


def proc_cmdline(pid: int) -> str:
    try:
        raw = Path(f"/proc/{pid}/cmdline").read_bytes()
    except OSError:
        return ""
    return raw.replace(b"\x00", b" ").decode("utf-8", "replace").strip()


def proc_rss_kb(pid: int) -> int:
    try:
        for line in Path(f"/proc/{pid}/status").read_text(encoding="utf-8").splitlines():
            if line.startswith("VmRSS:"):
                return int(line.split()[1])
    except (OSError, ValueError, IndexError):
        return 0
    return 0


def proc_ppid(pid: int) -> int:
    try:
        for line in Path(f"/proc/{pid}/status").read_text(encoding="utf-8").splitlines():
            if line.startswith("PPid:"):
                return int(line.split()[1])
    except (OSError, ValueError, IndexError):
        return 0
    return 0


def proc_uid(pid: int) -> int:
    try:
        for line in Path(f"/proc/{pid}/status").read_text(encoding="utf-8").splitlines():
            if line.startswith("Uid:"):
                return int(line.split()[1])
    except (OSError, ValueError, IndexError):
        return -1
    return -1


def iter_user_pids(uid: int) -> list[int]:
    pids: list[int] = []
    for entry in Path("/proc").iterdir():
        if not entry.name.isdigit():
            continue
        pid = int(entry.name)
        if proc_uid(pid) == uid:
            pids.append(pid)
    return pids


def is_protected(pid: int, self_pid: int) -> bool:
    if pid in {1, self_pid}:
        return True
    comm = proc_comm(pid)
    if comm in PROTECTED_COMMS:
        return True
    cmdline = proc_cmdline(pid)
    if "memory-guard.py" in cmdline:
        return True
    return False


def children_map(pids: list[int]) -> dict[int, list[int]]:
    kids: dict[int, list[int]] = defaultdict(list)
    pidset = set(pids)
    for pid in pids:
        parent = proc_ppid(pid)
        if parent in pidset:
            kids[parent].append(pid)
    return kids


def descendants(pid: int, kids: dict[int, list[int]]) -> list[int]:
    out = [pid]
    stack = [pid]
    while stack:
        current = stack.pop()
        for child in kids.get(current, []):
            out.append(child)
            stack.append(child)
    return out


def largest_hog(pids: list[int], self_pid: int) -> tuple[int, int, str] | None:
    best: tuple[int, int, str] | None = None
    for pid in pids:
        if is_protected(pid, self_pid):
            continue
        rss = proc_rss_kb(pid)
        if rss <= 0:
            continue
        if best is None or rss > best[1]:
            best = (pid, rss, proc_comm(pid) or str(pid))
    return best


def kill_tree(root: int, pids: list[int], self_pid: int, sig: signal.Signals) -> list[int]:
    kids = children_map(pids)
    killed: list[int] = []
    for pid in descendants(root, kids):
        if is_protected(pid, self_pid):
            continue
        try:
            os.kill(pid, sig)
            killed.append(pid)
        except OSError:
            continue
    return killed


def pressure_state(info: dict[str, int]) -> str:
    avail = info.get("MemAvailable", 0)
    swap_total = info.get("SwapTotal", 0)
    swap_free = info.get("SwapFree", 0)
    swap_used_ratio = 0.0
    if swap_total > 0:
        swap_used_ratio = (swap_total - swap_free) / swap_total
    if avail <= CRIT_AVAIL_KB:
        return "critical"
    if avail <= HARD_AVAIL_KB:
        return "hard"
    if avail <= SOFT_AVAIL_KB and swap_used_ratio >= SWAP_USED_RATIO:
        return "hard"
    if avail <= SOFT_AVAIL_KB:
        return "soft"
    return "ok"


def status() -> int:
    info = read_meminfo()
    uid = os.getuid()
    self_pid = os.getpid()
    pids = iter_user_pids(uid)
    hog = largest_hog(pids, self_pid)
    print(
        f"state={pressure_state(info)} "
        f"avail={info.get('MemAvailable', 0) / 1024 / 1024:.1f}G "
        f"swap_free={info.get('SwapFree', 0) / 1024 / 1024:.1f}G"
    )
    if hog:
        print(f"largest_hog pid={hog[0]} rss={hog[1] / 1024:.0f}M comm={hog[2]}")
    return 0


def watch() -> None:
    uid = os.getuid()
    self_pid = os.getpid()
    last_kill = 0.0
    last_notify = 0.0
    soft_notified = False

    while True:
        info = read_meminfo()
        state = pressure_state(info)
        avail_g = info.get("MemAvailable", 0) / 1024 / 1024
        now = time.monotonic()

        if state == "ok":
            soft_notified = False
            time.sleep(POLL_S)
            continue

        if state == "soft":
            if not soft_notified and now - last_notify >= NOTIFY_COOLDOWN_S:
                notify(
                    "Memory is getting tight",
                    f"{avail_g:.1f}G still available. Close heavy apps if this keeps dropping.",
                )
                last_notify = now
                soft_notified = True
            time.sleep(POLL_S)
            continue

        if now - last_kill < KILL_COOLDOWN_S:
            time.sleep(POLL_S)
            continue

        pids = iter_user_pids(uid)
        sig = signal.SIGKILL if state == "critical" else signal.SIGTERM
        killed: list[int] = []
        label = ""

        hog = largest_hog(pids, self_pid)
        if hog:
            label = f"{hog[2]} ({hog[1] / 1024:.0f}M)"
            killed = kill_tree(hog[0], pids, self_pid, sig)

        if killed:
            last_kill = now
            print(
                f"memory-guard {state}: avail={avail_g:.1f}G killed {label} pids={killed}",
                flush=True,
            )
            if now - last_notify >= NOTIFY_COOLDOWN_S:
                notify(
                    "Stopped a memory hog",
                    f"{label} was using too much RAM. {avail_g:.1f}G was left.",
                )
                last_notify = now
            if state != "critical":
                time.sleep(0.8)
                pids = iter_user_pids(uid)
                still = [pid for pid in killed if Path(f"/proc/{pid}").exists()]
                if still and pressure_state(read_meminfo()) in {"hard", "critical"}:
                    for pid in still:
                        try:
                            os.kill(pid, signal.SIGKILL)
                        except OSError:
                            pass
        time.sleep(POLL_S)


def main() -> int:
    if os.environ.get("MEMORY_GUARD_STATUS") == "1" or "--status" in sys.argv:
        return status()
    watch()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
