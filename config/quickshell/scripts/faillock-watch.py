#!/usr/bin/env python3
"""Notify when this user is temporarily locked out, and when the lock ends."""
from __future__ import annotations

import os
import re
import subprocess
import time
from datetime import datetime
from pathlib import Path

POLL_S = 1.0
FAILLOCK_CONF = Path("/etc/security/faillock.conf")
NOTIFY_SEND = "notify-send"
APP = "Login"
WHEN_RE = re.compile(
    r"^(\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2})\s+\S+\s+\S+\s+V\s*$"
)


def read_conf() -> tuple[int, int, int]:
    deny = 3
    fail_interval = 900
    unlock_time = 600
    try:
        text = FAILLOCK_CONF.read_text(encoding="utf-8")
    except OSError:
        return deny, fail_interval, unlock_time

    for raw in text.splitlines():
        line = raw.split("#", 1)[0].strip()
        if not line or "=" not in line:
            continue
        key, value = [part.strip() for part in line.split("=", 1)]
        if not value:
            continue
        try:
            number = int(value)
        except ValueError:
            continue
        if key == "deny":
            deny = number
        elif key == "fail_interval":
            fail_interval = number
        elif key == "unlock_time":
            unlock_time = number
    return deny, fail_interval, unlock_time


def failure_times(user: str) -> list[datetime]:
    try:
        result = subprocess.run(
            ["faillock", "--user", user],
            check=False,
            capture_output=True,
            text=True,
        )
    except OSError:
        return []
    times: list[datetime] = []
    for line in result.stdout.splitlines():
        match = WHEN_RE.match(line.strip())
        if not match:
            continue
        try:
            times.append(datetime.strptime(match.group(1), "%Y-%m-%d %H:%M:%S"))
        except ValueError:
            continue
    return times


def lock_state(user: str, now: datetime | None = None) -> tuple[bool, int, int]:
    """Return (locked, remaining_seconds, deny)."""
    deny, fail_interval, unlock_time = read_conf()
    now = now or datetime.now()
    recent = [
        stamp
        for stamp in failure_times(user)
        if 0 <= (now - stamp).total_seconds() <= fail_interval
    ]
    if len(recent) < deny:
        return False, 0, deny

    latest = max(recent)
    if unlock_time == 0:
        return True, 0, deny

    remaining = int(unlock_time - (now - latest).total_seconds())
    if remaining <= 0:
        return False, 0, deny
    return True, remaining, deny


def remaining_text(seconds: int, unlock_time: int) -> str:
    if unlock_time == 0:
        return "It stays locked until the failed-login count is reset."
    if seconds <= 0:
        return "It should unlock shortly."
    minutes = max(1, (seconds + 59) // 60)
    if minutes == 1:
        return "Try again in about 1 minute."
    return f"Try again in about {minutes} minutes."


def notify(summary: str, body: str, urgency: str) -> None:
    subprocess.run(
        [NOTIFY_SEND, "-a", APP, "-u", urgency, "--", summary, body],
        check=False,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


def watch() -> None:
    user = os.environ.get("USER") or Path.home().name
    locked = False
    while True:
        now_locked, remaining, deny = lock_state(user)
        _, _, unlock_time = read_conf()
        if now_locked and not locked:
            notify(
                "Account locked",
                f"{user} is temporarily locked after {deny} failed login attempts. "
                + remaining_text(remaining, unlock_time),
                "critical",
            )
        elif locked and not now_locked:
            notify(
                "Account unlocked",
                f"{user} can sign in again.",
                "normal",
            )
        locked = now_locked
        time.sleep(POLL_S)


def main() -> int:
    user = os.environ.get("USER") or Path.home().name
    if os.environ.get("FAILLOCK_WATCH_STATUS") == "1":
        locked, remaining, deny = lock_state(user)
        print(f"user={user} locked={locked} remaining={remaining}s deny={deny}")
        return 0
    watch()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
