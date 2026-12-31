#!/usr/bin/env python3
"""Toggle the MangoHud overlay of the window owned by PID.

Prints "toggled" when that window has an overlay. Prints nothing otherwise.
"""
import os
import socket
import sys
import time

PREFIX = "@mangohud-"


def read(path):
    try:
        with open(path, errors="replace") as fh:
            return fh.read()
    except OSError:
        return ""


def sockets():
    found = {}
    for line in read("/proc/net/unix").splitlines():
        cols = line.split()
        # 00010000 marks a listening socket
        if len(cols) >= 8 and cols[7].startswith(PREFIX) and cols[3] == "00010000":
            found[f"socket:[{cols[6]}]"] = cols[7]
    return found


def owned(pid, found):
    try:
        fds = os.listdir(f"/proc/{pid}/fd")
    except OSError:
        return []
    names = []
    for fd in fds:
        try:
            name = found.get(os.readlink(f"/proc/{pid}/fd/{fd}"))
        except OSError:
            continue
        if name:
            names.append(name)
    return names


def steam_game(pid):
    for item in read(f"/proc/{pid}/environ").split("\0"):
        if item.startswith("SteamGameId=") and item not in ("SteamGameId=", "SteamGameId=0"):
            return item
    return None


def find(pid, found):
    names = owned(pid, found)
    if names:
        return names
    # Another process of the same Steam game may own the overlay.
    game = steam_game(pid)
    if not game:
        return []
    for other in os.listdir("/proc"):
        if other.isdigit() and steam_game(other) == game:
            names += owned(other, found)
    return names


def main():
    found = sockets()
    names = find(int(sys.argv[1]), found) if found else []
    conns = []
    for name in names:
        conn = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        conn.settimeout(0.5)
        try:
            conn.connect("\0" + name[1:])
            conn.sendall(b":hud;")
            conns.append(conn)
        except OSError:
            conn.close()
    if not conns:
        return 1
    print("toggled", flush=True)
    # MangoHud reads once per frame, so hold the connection open in the background.
    if os.fork() == 0:
        os.setsid()
        os.closerange(0, 3)
        time.sleep(0.5)
        os._exit(0)
    return 0


if __name__ == "__main__":
    sys.exit(main())
