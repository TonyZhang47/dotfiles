#!/usr/bin/env python3
"""Notify when a terminal command is waiting for the user to type."""
from __future__ import annotations

import json
import os
import re
import subprocess
import time
from pathlib import Path

POLL_S = 0.45
SETTLE_S = 0.8
NOTIFY_SEND = "notify-send"

SHELLS = {"fish", "bash", "zsh", "sh", "dash", "nu", "xonsh"}
INTERACTIVE = {
    "nvim",
    "vim",
    "vi",
    "nano",
    "emacs",
    "less",
    "more",
    "most",
    "man",
    "htop",
    "btop",
    "top",
    "yazi",
    "ranger",
    "lf",
    "fzf",
    "ncspot",
    "ncmpcpp",
    "cmus",
    "tmux",
    "screen",
    "gdb",
    "lldb",
    "helix",
    "hx",
    "kak",
    "micro",
    "lazygit",
    "tig",
    "gitui",
    "weechat",
    "mutt",
    "neomutt",
    "aerc",
}

READ_WCHAN = ("wait_woken", "n_tty_read", "tty_read")
POLL_WCHAN = (
    "poll_schedule_timeout",
    "do_poll",
    "do_select",
    "do_sys_poll",
    "epoll_wait",
    "epoll_pwait",
    "do_epoll_wait",
)

PROMPT_RE = re.compile(
    r"""(?ix)
    (
        password
        | passphrase
        | passcode
        | \[\s*[yn]\s*/\s*[yn]\s*\]
        | \(\s*yes\s*/\s*no\s*\)
        | proceed\s+with
        | are\s+you\s+sure
        | press\s+(enter|return|any\s+key)
        | overwrite
        | continue\s*\?
        | \?\s*$
        | :\s*$
        | >\s*$
    )
    """
)
SHELL_PROMPT_RE = re.compile(r"[❯$#]\s*$")
_STATS: dict[int, dict[str, int | str]] = {}


def read_text(path: Path) -> str:
    try:
        return path.read_text(encoding="utf-8", errors="replace").strip()
    except OSError:
        return ""


def parse_stat(pid: int) -> dict[str, int | str] | None:
    cached = _STATS.get(pid)
    if cached is not None:
        return cached
    data = read_text(Path(f"/proc/{pid}/stat"))
    if not data:
        return None
    rparen = data.rfind(")")
    if rparen < 0:
        return None
    comm = data[data.find("(") + 1 : rparen]
    rest = data[rparen + 2 :].split()
    if len(rest) < 6:
        return None
    parsed = {
        "pid": pid,
        "comm": comm,
        "state": rest[0],
        "ppid": int(rest[1]),
        "pgrp": int(rest[2]),
        "session": int(rest[3]),
        "tty_nr": int(rest[4]),
        "tpgid": int(rest[5]),
    }
    _STATS[pid] = parsed
    return parsed


def cmdline(pid: int) -> str:
    raw = Path(f"/proc/{pid}/cmdline").read_bytes() if Path(f"/proc/{pid}/cmdline").exists() else b""
    text = raw.replace(b"\x00", b" ").decode("utf-8", "replace").strip()
    return text or read_text(Path(f"/proc/{pid}/comm"))


def comm_name(pid: int) -> str:
    return read_text(Path(f"/proc/{pid}/comm")).lower()


def fd0_path(pid: int) -> str:
    try:
        return os.readlink(f"/proc/{pid}/fd/0")
    except OSError:
        return ""


def wchan(pid: int) -> str:
    return read_text(Path(f"/proc/{pid}/wchan"))


def thread_wchans(pid: int) -> list[str]:
    found: list[str] = []
    task = Path(f"/proc/{pid}/task")
    if not task.is_dir():
        value = wchan(pid)
        return [value] if value else []
    for tid_dir in task.iterdir():
        value = read_text(tid_dir / "wchan")
        if value:
            found.append(value)
    return found


def wchan_matches(values: list[str], needles: tuple[str, ...]) -> bool:
    return any(any(needle in value for needle in needles) for value in values)


def iter_pids() -> list[int]:
    pids: list[int] = []
    for entry in Path("/proc").iterdir():
        if entry.name.isdigit():
            pids.append(int(entry.name))
    return pids


def refresh_stats() -> None:
    _STATS.clear()
    for pid in iter_pids():
        parse_stat(pid)


def processes_in_pgrp(pgrp: int) -> list[int]:
    found: list[int] = []
    stats = _STATS or {pid: parse_stat(pid) for pid in iter_pids()}
    for pid, stat in stats.items():
        if stat and stat["pgrp"] == pgrp:
            found.append(pid)
    return found


def uid_of(pid: int) -> int | None:
    for line in read_text(Path(f"/proc/{pid}/status")).splitlines():
        if line.startswith("Uid:"):
            parts = line.split()
            if len(parts) >= 2:
                return int(parts[1])
    return None


def kitty_sockets() -> list[Path]:
    sockets: list[Path] = []
    for folder in (Path("/tmp"), Path(os.environ.get("XDG_RUNTIME_DIR", "/tmp"))):
        if not folder.is_dir():
            continue
        for path in folder.glob("kitty*"):
            try:
                if path.is_socket():
                    sockets.append(path)
            except OSError:
                continue
    unique: list[Path] = []
    seen: set[str] = set()
    for path in sockets:
        key = str(path.resolve()) if path.exists() else str(path)
        if key not in seen:
            seen.add(key)
            unique.append(path)
    return unique


def kitty_windows() -> list[dict]:
    windows: list[dict] = []
    for sock in kitty_sockets():
        try:
            raw = subprocess.check_output(
                ["kitty", "@", "--to", f"unix:{sock}", "ls"],
                stderr=subprocess.DEVNULL,
                timeout=1.5,
            )
        except (subprocess.SubprocessError, OSError):
            continue
        try:
            payload = json.loads(raw)
        except json.JSONDecodeError:
            continue
        sock_pid = 0
        suffix = sock.name.rsplit("-", 1)[-1]
        if suffix.isdigit():
            sock_pid = int(suffix)
        for os_win in payload:
            os_pid = os_win.get("pid") or sock_pid
            for tab in os_win.get("tabs", []):
                for win in tab.get("windows", []):
                    windows.append(
                        {
                            "socket": sock,
                            "os_pid": os_pid,
                            "id": win.get("id"),
                            "pid": win.get("pid"),
                            "title": win.get("title") or "",
                            "focused": bool(win.get("is_focused")),
                            "os_focused": bool(os_win.get("is_focused")),
                        }
                    )
    return windows


def kitty_screen_text(socket: Path, window_id: int) -> str:
    try:
        raw = subprocess.check_output(
            [
                "kitty",
                "@",
                "--to",
                f"unix:{socket}",
                "get-text",
                "--match",
                f"id:{window_id}",
                "--extent",
                "screen",
            ],
            stderr=subprocess.DEVNULL,
            timeout=1.5,
        )
    except (subprocess.SubprocessError, OSError):
        return ""
    return raw.decode("utf-8", "replace")


def last_content_line(text: str) -> str:
    for line in reversed(text.splitlines()):
        stripped = line.strip()
        if stripped:
            return stripped
    return ""


def looks_like_prompt(line: str) -> bool:
    if not line or SHELL_PROMPT_RE.search(line):
        return False
    return bool(PROMPT_RE.search(line))


def hypr_active() -> tuple[str, int]:
    try:
        raw = subprocess.check_output(
            ["hyprctl", "activewindow", "-j"],
            stderr=subprocess.DEVNULL,
            timeout=1.0,
        )
        data = json.loads(raw)
    except (subprocess.SubprocessError, OSError, json.JSONDecodeError):
        return "", 0
    return str(data.get("class") or ""), int(data.get("pid") or 0)


def window_is_focused(win: dict, active_class: str, active_pid: int) -> bool:
    if not win.get("focused") or not win.get("os_focused"):
        return False
    cls = active_class.lower()
    if "kitty" not in cls:
        return False
    os_pid = int(win.get("os_pid") or 0)
    return os_pid == 0 or os_pid == active_pid


def command_label(pids: list[int]) -> str:
    names: list[str] = []
    for pid in pids:
        name = comm_name(pid)
        if name and name not in SHELLS and name not in names:
            names.append(name)
    if not names:
        return "A command"
    if len(names) == 1:
        return names[0]
    return f"{names[0]} ({', '.join(names[1:3])})"


def foreground_waiting(shell_pid: int) -> tuple[bool, str, str]:
    """Return (waiting, command, reason) for the shell's tty foreground group."""
    stat = parse_stat(shell_pid)
    if not stat:
        return False, "", ""
    tpgid = int(stat["tpgid"])
    if tpgid <= 0 or tpgid == shell_pid:
        return False, "", ""

    fg = processes_in_pgrp(tpgid)
    if not fg:
        return False, "", ""

    names = {comm_name(pid) for pid in fg}
    if names & INTERACTIVE:
        return False, "", ""
    if names and names <= SHELLS:
        return False, "", ""

    label = command_label(fg)
    tty_readers: list[int] = []
    pollers: list[int] = []
    for pid in fg:
        if uid_of(pid) not in (None, os.getuid()):
            continue
        fd0 = fd0_path(pid)
        if not fd0.startswith("/dev/pts/") and fd0 != "/dev/tty":
            continue
        chans = thread_wchans(pid)
        if wchan_matches(chans, READ_WCHAN):
            tty_readers.append(pid)
        elif wchan_matches(chans, POLL_WCHAN):
            pollers.append(pid)

    if tty_readers:
        return True, label, "read"
    if pollers:
        return True, label, "poll"
    return False, label, ""


def notify(summary: str, body: str) -> None:
    subprocess.run(
        [
            NOTIFY_SEND,
            "-a",
            "Terminal",
            "-u",
            "critical",
            "--",
            summary,
            body,
        ],
        check=False,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


def scan() -> list[dict]:
    refresh_stats()
    active_class, active_pid = hypr_active()
    hits: list[dict] = []
    seen_shells: set[int] = set()

    for win in kitty_windows():
        shell_pid = int(win.get("pid") or 0)
        if shell_pid <= 0:
            continue
        seen_shells.add(shell_pid)
        prompt = ""
        if win.get("id") is not None:
            prompt = last_content_line(kitty_screen_text(win["socket"], int(win["id"])))
        waiting, label, reason = foreground_waiting(shell_pid)
        if not waiting:
            # Builtins such as fish/bash `read` keep the shell in the foreground.
            stat = parse_stat(shell_pid)
            if (
                stat
                and int(stat["tpgid"]) == shell_pid
                and looks_like_prompt(prompt)
            ):
                waiting = True
                label = comm_name(shell_pid) or "shell"
                reason = "shell-read"
        if not waiting:
            continue
        if reason == "poll" and not looks_like_prompt(prompt):
            continue
        focused = window_is_focused(win, active_class, active_pid)
        hits.append(
            {
                "key": f"kitty:{shell_pid}:{parse_stat(shell_pid)['tpgid'] if parse_stat(shell_pid) else 0}",
                "label": label,
                "prompt": prompt,
                "title": win.get("title") or "",
                "focused": focused,
                "reason": reason,
            }
        )

    # Other terminals, including Cursor's, using the same tty wait check.
    uid = os.getuid()
    for pid, stat in list(_STATS.items()):
        name = str(stat.get("comm") or "").lower()
        if name not in SHELLS:
            continue
        if uid_of(pid) != uid:
            continue
        if pid in seen_shells:
            continue
        fd0 = fd0_path(pid)
        if not fd0.startswith("/dev/pts/"):
            continue
        waiting, label, reason = foreground_waiting(pid)
        if not waiting or reason != "read":
            continue
        hits.append(
            {
                "key": f"pts:{fd0}:{parse_stat(pid)['tpgid'] if parse_stat(pid) else 0}",
                "label": label,
                "prompt": "",
                "title": fd0,
                "focused": False,
                "reason": reason,
            }
        )
    return hits


def watch() -> None:
    pending: dict[str, float] = {}
    notified: set[str] = set()

    while True:
        now = time.monotonic()
        hits = {item["key"]: item for item in scan()}
        for key, item in hits.items():
            pending.setdefault(key, now)
            if item["focused"]:
                continue
            if key in notified:
                continue
            if now - pending[key] < SETTLE_S:
                continue
            prompt = item["prompt"]
            body = item["label"]
            if prompt:
                body = f"{item['label']}: {prompt}"
            elif item["title"]:
                body = f"{item['label']} in {item['title']}"
            notify("Terminal needs input", body)
            notified.add(key)

        for key in list(pending):
            if key not in hits:
                pending.pop(key, None)
                notified.discard(key)

        time.sleep(POLL_S)


def main() -> int:
    if os.environ.get("TERMINAL_INPUT_WATCH_ONCE") == "1":
        print(json.dumps(scan(), indent=2))
        return 0
    watch()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
