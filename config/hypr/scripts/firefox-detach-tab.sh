#!/usr/bin/env python3
"""Super+D: move the current Firefox Developer Edition tab into a floating window."""
from __future__ import annotations

import fcntl
import json
import subprocess
import sys
import time

CLASS = "firefox-developer-edition"
OFFSET = 48
LOCK_PATH = "/tmp/firefox-detach-tab.lock"
RULE_NAME = "firefox-detach-spawn"


def hyprctl(*args: str) -> str:
    result = subprocess.run(
        ["hyprctl", *args],
        check=False,
        capture_output=True,
        text=True,
    )
    return result.stdout


def hypr_json(*args: str):
    raw = hyprctl(*args)
    if not raw.strip():
        return None
    try:
        return json.loads(raw)
    except json.JSONDecodeError:
        return None


def dispatch(expr: str) -> None:
    hyprctl("eval", f"hl.dispatch({expr})")


def set_spawn_rule(enabled: bool, x: int = 0, y: int = 0) -> None:
    enabled_lua = "true" if enabled else "false"
    hyprctl(
        "eval",
        "hl.window_rule({ "
        f'name = "{RULE_NAME}", '
        f"enabled = {enabled_lua}, "
        'match = { class = "^firefox-developer-edition$" }, '
        "float = true, "
        f"move = {{ {x}, {y} }} "
        "})",
    )


def firefox_windows() -> list[dict]:
    clients = hypr_json("clients", "-j") or []
    windows = []
    for client in clients:
        class_name = str(client.get("class") or "").lower()
        if class_name == CLASS and client.get("address"):
            windows.append(client)
    return windows


def window_by_address(address: str) -> dict | None:
    for client in hypr_json("clients", "-j") or []:
        if client.get("address") == address:
            return client
    return None


def monitor_info(monitor_id) -> tuple[int, int, int, int]:
    monitors = hypr_json("monitors", "-j") or []
    chosen = None
    for monitor in monitors:
        if monitor.get("id") == monitor_id:
            chosen = monitor
            break
    if chosen is None and monitors:
        chosen = monitors[0]
    if chosen is None:
        return 0, 0, 1920, 1200

    scale = float(chosen.get("scale") or 1) or 1.0
    width = int(round(float(chosen.get("width") or 1920) / scale))
    height = int(round(float(chosen.get("height") or 1200) / scale))
    reserved = chosen.get("reserved") or [0, 0, 0, 0]
    left, top, right, bottom = (int(v) for v in reserved[:4])
    x = int(chosen.get("x") or 0)
    y = int(chosen.get("y") or 0)
    return x, y, max(1, width - left - right), max(1, height - top - bottom)


def clamp(value: int, low: int, high: int) -> int:
    if high < low:
        return low
    return max(low, min(value, high))


def spawn_size(mon_w: int, mon_h: int) -> tuple[int, int]:
    return max(1, int(round(mon_w * 0.52))), max(1, int(round(mon_h * 0.58)))


def target_position(source: dict) -> tuple[int, int]:
    src_at = source.get("at") or [0, 0]
    mon_x, mon_y, mon_w, mon_h = monitor_info(source.get("monitor"))
    new_w, new_h = spawn_size(mon_w, mon_h)
    local_x = int(src_at[0]) - mon_x + OFFSET
    local_y = int(src_at[1]) - mon_y + OFFSET
    x = clamp(local_x, 0, mon_w - new_w)
    y = clamp(local_y, 0, mon_h - new_h)
    return x, y


def main() -> int:
    lock = open(LOCK_PATH, "w", encoding="utf-8")
    try:
        fcntl.flock(lock.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        return 0

    active = hypr_json("activewindow", "-j") or {}
    active_class = str(active.get("class") or "").lower()
    source_addr = str(active.get("address") or "")
    if active_class != CLASS or not source_addr:
        return 0

    source = window_by_address(source_addr) or active
    before = {client["address"] for client in firefox_windows()}
    if source_addr not in before:
        return 0

    spawn_x, spawn_y = target_position(source)
    set_spawn_rule(True, spawn_x, spawn_y)

    try:
        # Give Super a moment to come up so Firefox sees Ctrl+Alt+D.
        time.sleep(0.12)
        dispatch(
            "hl.dsp.send_shortcut({ "
            f'mods = "CTRL ALT", key = "D", window = "address:{source_addr}" '
            "})"
        )

        new_addr = ""
        for _ in range(40):
            for client in firefox_windows():
                address = client["address"]
                if address not in before:
                    new_addr = address
                    break
            if new_addr:
                break
            time.sleep(0.05)

        if not new_addr:
            return 0

        dispatch(f'hl.dsp.window.bring_to_top({{ window = "address:{new_addr}" }})')
        dispatch(f'hl.dsp.focus({{ window = "address:{new_addr}" }})')
        return 0
    finally:
        set_spawn_rule(False)


if __name__ == "__main__":
    sys.exit(main())
