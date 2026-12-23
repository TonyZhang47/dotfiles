#!/usr/bin/env python3
"""Wallpaper collections for the Quickshell picker."""
from __future__ import annotations

import hashlib
import json
import os
import subprocess
from pathlib import Path

HOME = Path.home()
STATIC_DIR = HOME / ".config/wallpapers"
LIVE_DIR = HOME / ".config/live-wallpapers"
STATE_FILE = HOME / ".config/cardpaper/state.json"
THUMB_DIR = HOME / ".cache/cardpaper/cards"
THUMB_SCRIPT = HOME / ".config/quickshell/scripts/card-thumb.py"
THUMB_W = 576
THUMB_H = 864
STATIC_EXT = {".jpg", ".jpeg", ".png", ".webp"}
LIVE_EXT = {".gif", ".webp", ".mp4", ".webm", ".mkv", ".mov"}
VIDEO_EXT = {".mp4", ".webm", ".mkv", ".mov"}


def prettify(name: str) -> str:
    import re

    cleaned = re.sub(r"[-_.]?\d{3,5}x\d{1,5}([-_.].*)?$", "", name)
    cleaned = re.sub(r"[-_]+", " ", cleaned).strip()
    return cleaned or name


def read_current() -> str:
    try:
        return (STATIC_DIR / ".current").read_text().strip()
    except OSError:
        return ""


def load_state() -> dict:
    try:
        parsed = json.loads(STATE_FILE.read_text())
    except (OSError, json.JSONDecodeError):
        parsed = {}
    favorites = [p for p in parsed.get("favorites", []) if isinstance(p, str)]
    groups = [
        g
        for g in parsed.get("groups", [])
        if isinstance(g, dict) and isinstance(g.get("name"), str) and isinstance(g.get("paths"), list)
    ]
    return {
        "favorites": favorites,
        "groups": groups,
        "lastCollection": parsed.get("lastCollection") if isinstance(parsed.get("lastCollection"), str) else "",
        "lastFile": parsed.get("lastFile") if isinstance(parsed.get("lastFile"), str) else "",
    }


def save_state(state: dict) -> None:
    STATE_FILE.parent.mkdir(parents=True, exist_ok=True)
    STATE_FILE.write_text(json.dumps(state, indent=2) + "\n")


def card_thumb(path: str) -> str:
    src = Path(path)
    try:
        stat = src.stat()
    except OSError:
        return path
    key = hashlib.sha256(f"{path}|{stat.st_mtime_ns}|{stat.st_size}|{THUMB_W}x{THUMB_H}".encode()).hexdigest()
    dest = THUMB_DIR / f"{key}.jpg"
    if dest.exists() and dest.stat().st_size > 0:
        return str(dest)
    try:
        THUMB_DIR.mkdir(parents=True, exist_ok=True)
        subprocess.run(
            ["python3", str(THUMB_SCRIPT), path, str(dest), str(THUMB_W), str(THUMB_H)],
            check=True,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
    except (OSError, subprocess.CalledProcessError):
        return path
    return str(dest) if dest.exists() else path


def images_in(directory: Path, exts: set[str], kind: str, folder: str) -> list[dict]:
    if not directory.is_dir():
        return []
    items = []
    for entry in directory.iterdir():
        if not entry.is_file():
            continue
        base = entry.name
        if base.startswith(".") or base.startswith("preview-"):
            continue
        if entry.suffix.lower() not in exts:
            continue
        stem = entry.stem
        preview = directory / f"preview-{stem}.jpg"
        file = str(entry)
        source = file if kind == "static" else (str(preview) if preview.exists() else file)
        items.append(
            {
                "id": f"live:{stem}" if kind == "live" else stem,
                "name": stem,
                "pretty": prettify(stem),
                "file": file,
                "preview": str(preview) if preview.exists() else file,
                "thumb": card_thumb(source),
                "kind": kind,
                "folder": folder,
                "video": entry.suffix.lower() in VIDEO_EXT or kind == "live",
            }
        )
    items.sort(key=lambda item: item["name"].lower())
    return items


def subdirs(directory: Path) -> list[str]:
    if not directory.is_dir():
        return []
    names = [p.name for p in directory.iterdir() if p.is_dir() and not p.name.startswith(".")]
    names.sort(key=str.lower)
    return names


def load_library() -> list[dict]:
    items: list[dict] = []
    for folder in subdirs(STATIC_DIR):
        items.extend(images_in(STATIC_DIR / folder, STATIC_EXT, "static", folder))
    return items


def collections_from(library: list[dict]) -> list[dict]:
    collections = []
    for folder in subdirs(STATIC_DIR):
        grouped = [item for item in library if item["folder"] == folder]
        if grouped:
            collections.append({"id": f"folder:{folder}", "name": prettify(folder), "items": grouped})
    return collections


def restore_focus(collections: list[dict], last_collection: str, last_file: str, current: str) -> dict:
    for i, entry in enumerate(collections):
        if entry["id"] == last_collection:
            for j, item in enumerate(entry["items"]):
                if item["file"] == last_file:
                    return {"collection": i, "index": j}
            if entry["items"]:
                return {"collection": i, "index": 0}
    for i, entry in enumerate(collections):
        for j, item in enumerate(entry["items"]):
            if item["file"] == current:
                return {"collection": i, "index": j}
    return {"collection": 0, "index": 0}


def snapshot() -> dict:
    saved = load_state()
    library = load_library()
    collections = collections_from(library)
    current = read_current()
    focus = restore_focus(collections, saved["lastCollection"], saved["lastFile"], current)
    return {
        "library": library,
        "collections": collections,
        "favorites": saved["favorites"],
        "groups": saved["groups"],
        "current": current,
        "collection": focus["collection"],
        "index": focus["index"],
        "lastCollection": saved["lastCollection"],
        "lastFile": saved["lastFile"],
    }


def main() -> None:
    import sys

    cmd = sys.argv[1] if len(sys.argv) > 1 else "list"
    if cmd == "list":
        print(json.dumps(snapshot()))
        return
    if cmd == "save":
        raw = sys.argv[2] if len(sys.argv) > 2 else (sys.stdin.read() or "{}")
        payload = json.loads(raw)
        saved = load_state()
        saved["favorites"] = payload.get("favorites", saved["favorites"])
        saved["groups"] = payload.get("groups", saved["groups"])
        saved["lastCollection"] = payload.get("lastCollection", saved["lastCollection"])
        saved["lastFile"] = payload.get("lastFile", saved["lastFile"])
        save_state(saved)
        print(json.dumps({"ok": True}))
        return
    raise SystemExit(f"unknown command: {cmd}")


if __name__ == "__main__":
    main()
