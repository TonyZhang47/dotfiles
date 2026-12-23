#!/usr/bin/env python3
"""Capture every mapped window for the Super+Tab overview."""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path

SKIP = {"", "rofi", "gjs"}
KEEP_FILES = {"screen.jpg", "screen.png", "layout.json"}
RUN = Path(os.environ.get("XDG_RUNTIME_DIR") or "/tmp") / "qs-overview"
LAYOUT = RUN / "layout.json"
GRIM = str(Path.home() / ".local/bin/grim")
if not Path(GRIM).is_file():
    GRIM = shutil.which("grim") or "grim"


def hypr(*args: str) -> str:
    proc = subprocess.run(
        ["hyprctl", *args],
        check=False,
        capture_output=True,
        text=True,
    )
    return proc.stdout or ""


def logical_monitor() -> dict:
    try:
        monitors = json.loads(hypr("-j", "monitors") or "[]")
    except json.JSONDecodeError:
        monitors = []
    mon = next((m for m in monitors if m.get("focused")), monitors[0] if monitors else {})
    scale = float(mon.get("scale") or 1) or 1
    width = int(round(float(mon.get("width") or 1920) / scale))
    height = int(round(float(mon.get("height") or 1080) / scale))
    return {
        "name": mon.get("name") or "eDP-1",
        "w": max(1, width),
        "h": max(1, height),
    }


def wallpaper() -> str:
    path = Path.home() / ".config/wallpapers/.current"
    try:
        current = path.read_text().strip()
    except OSError:
        return ""
    return current if current and Path(current).is_file() else ""


def windows() -> list[dict]:
    try:
        clients = json.loads(hypr("-j", "clients") or "[]")
    except json.JSONDecodeError:
        return []
    out = []
    for client in clients:
        cls = str(client.get("class") or "")
        if not client.get("mapped") or client.get("hidden"):
            continue
        if cls.lower() in SKIP:
            continue
        address = str(client.get("address") or "")
        stable = str(client.get("stableId") or "")
        if not address or not stable:
            continue
        at = client.get("at") or [0, 0]
        size = client.get("size") or [0, 0]
        workspace = client.get("workspace") or {}
        dest = RUN / f"{stable}.jpg"
        out.append(
            {
                "address": address,
                "stableId": stable,
                "class": cls,
                "title": str(client.get("title") or "").replace("\n", " ").strip() or cls,
                "ws": int(workspace.get("id") or 0),
                "x": int(at[0] if len(at) > 0 else 0),
                "y": int(at[1] if len(at) > 1 else 0),
                "w": max(1, int(size[0] if len(size) > 0 else 1)),
                "h": max(1, int(size[1] if len(size) > 1 else 1)),
                "focus": int(client.get("focusHistoryID") or 9999),
                "fullscreen": int(client.get("fullscreen") or 0),
                "floating": bool(client.get("floating")),
                "thumb": str(dest) if dest.is_file() else "",
            }
        )
    out.sort(key=lambda w: (w["ws"], -w["focus"]))
    return out


def active_workspace() -> int:
    try:
        active = json.loads(hypr("-j", "activeworkspace") or "{}")
        return int(active.get("id") or 1)
    except (json.JSONDecodeError, TypeError, ValueError):
        return 1


def write_layout(payload: dict) -> None:
    tmp = LAYOUT.with_suffix(".part.json")
    tmp.write_text(json.dumps(payload))
    tmp.replace(LAYOUT)


def capture(stable: str, dest: Path) -> bool:
    dest.parent.mkdir(parents=True, exist_ok=True)
    tmp = dest.with_suffix(".part.jpg")
    proc = subprocess.run(
        [GRIM, "-t", "jpeg", "-q", "82", "-T", stable, str(tmp)],
        check=False,
        capture_output=True,
        text=True,
    )
    if proc.returncode == 0 and tmp.is_file() and tmp.stat().st_size > 0:
        tmp.replace(dest)
        return True
    if tmp.exists():
        tmp.unlink(missing_ok=True)
    return dest.is_file()


def snapshot(items: list[dict], active_id: int, done: bool) -> dict:
    return {
        "monitor": logical_monitor(),
        "active": active_id,
        "wallpaper": wallpaper(),
        "windows": items,
        "done": done,
    }


def capture_group(items: list[dict], group: list[dict], payload: dict) -> None:
    if not group:
        return
    jobs = {}
    with ThreadPoolExecutor(max_workers=8) as pool:
        for item in group:
            dest = RUN / f"{item['stableId']}.jpg"
            jobs[pool.submit(capture, item["stableId"], dest)] = (item, dest)
        for future in as_completed(jobs):
            item, dest = jobs[future]
            ok = False
            try:
                ok = bool(future.result())
            except Exception:
                ok = False
            item["thumb"] = str(dest) if ok else ""


def main() -> None:
    RUN.mkdir(parents=True, exist_ok=True)
    items = windows()
    active_id = active_workspace()
    payload = snapshot(items, active_id, False)
    write_layout(payload)
    if "--layout-only" in sys.argv:
        print(json.dumps(payload))
        return

    current = [item for item in items if item["ws"] == active_id]
    nearby = [item for item in items if item["ws"] != active_id and abs(item["ws"] - active_id) <= 1]
    rest = [item for item in items if item not in current and item not in nearby]
    capture_group(items, current, payload)
    capture_group(items, nearby, payload)
    capture_group(items, rest, payload)

    keep = {f"{item['stableId']}.jpg" for item in items} | KEEP_FILES
    for stale in RUN.iterdir():
        if stale.name not in keep and stale.suffix in {".png", ".jpg", ".part.png", ".part.jpg", ".part.json"}:
            stale.unlink(missing_ok=True)

    payload["done"] = True
    write_layout(payload)
    print(json.dumps(payload))


if __name__ == "__main__":
    main()
