#!/usr/bin/env python3
"""Active mako notifications plus the dismissed history, as JSON."""

import json
import subprocess


def field(item, key):
    value = item.get(key, "")
    if isinstance(value, dict) and "data" in value:
        value = value["data"]
    if value is None or isinstance(value, (list, dict)):
        return ""
    return str(value)


def load(kind):
    try:
        out = subprocess.check_output(["makoctl", kind, "-j"], text=True, stderr=subprocess.DEVNULL)
    except (OSError, subprocess.CalledProcessError):
        return []
    try:
        data = json.loads(out or "[]")
    except json.JSONDecodeError:
        return []
    if isinstance(data, dict):
        data = data.get("data", [])
    if not isinstance(data, list):
        return []
    rows = []
    for item in data:
        if not isinstance(item, dict):
            continue
        ident = item.get("id", "")
        if isinstance(ident, dict):
            ident = ident.get("data", "")
        rows.append(
            {
                "id": ident,
                "app": field(item, "app-name") or "Desktop",
                "summary": field(item, "summary") or "Notification",
                "body": field(item, "body"),
            }
        )
    return rows


def main():
    active = load("list")
    history = load("history")
    notes = []
    for item in active:
        item["kind"] = "active"
        notes.append(item)
    for index, item in enumerate(history):
        item["kind"] = "history"
        item["restore"] = index == 0
        notes.append(item)
    print(json.dumps(notes))


if __name__ == "__main__":
    main()
