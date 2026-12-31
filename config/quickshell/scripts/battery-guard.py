#!/usr/bin/env python3
"""Low-battery warnings, including when a connected charger can't keep up.

20% and 15%: warn while the battery is draining. On a charger, also drop
from the Performance profile to Balanced.
5%: always warn. If the battery is still draining, close heavy apps.
"""
from __future__ import annotations

import json
import os
import re
import signal
import subprocess
import sys
import time
from collections import defaultdict
from dataclasses import dataclass, field
from pathlib import Path

POWER = Path("/sys/class/power_supply")
PROFILE = Path("/sys/firmware/acpi/platform_profile")
STATE = Path(os.environ.get("XDG_RUNTIME_DIR", "/tmp")) / "battery-guard.json"

POLL_S = 3.0
WARN, LOW, CRITICAL = 20, 15, 5
REARM = 3  # points above a threshold before it can fire again
CONFIRM_POLLS = 2  # ignore a single odd reading
PLUG_GRACE_S = 20.0  # readings settle after the charger is connected
DISCHARGE_S = 20.0  # how long "Discharging" must last on a charger
DROP_S = 15.0  # how long a lost percentage point must last on a charger

SAMPLE_S = 5.0
HEAVY_CPU = 0.5  # share of one CPU core
HEAVY_GPU = 0.2  # share of a GPU engine
HEAVY_VRAM_MIB = 1024
CLOSE_WAIT_S = 6.0
TERM_WAIT_S = 4.0

# Never closed. Their children count as separate apps.
BOUNDARY = {
    "systemd", "(sd-pam)", "init", "Hyprland", "start-hyprland", "Xwayland",
    "qs", "quickshell", "mako", "hypridle", "hyprlock", "hyprsunset",
    "hyprpolkitagent", "awww-daemon", "swww-daemon", "mpvpaper", "pipewire",
    "pipewire-pulse", "wireplumber", "easyeffects", "dbus-broker",
    "dbus-broker-lau", "dbus-daemon", "gnome-keyring-d", "keyd", "rofi",
    "opensnitch-ui", "playerctld", "ly",
    "kitty", "ghostty", "foot", "alacritty", "wezterm-gui", "tmux: server",
    "tmux: client", "bash", "sh", "dash", "zsh", "fish", "nu", "nvim", "vim",
    "steam", "steamwebhelper", "srt-logger", "srt-bwrap", "pv-adverb",
    "steam-runtime-l", "steam-runtime-s",
}
BOUNDARY_PREFIX = ("xdg-", "gvfs", "at-spi", "polkit")
# Interrupting these can damage the system or files. The whole app is spared.
NO_INTERRUPT = {
    "sudo", "pkexec", "su", "doas", "pacman", "yay", "paru", "makepkg",
    "timeshift", "rsync", "dd", "cp", "mv", "mkfs", "flatpak",
    "fwupdmgr", "git",
}
GAME_SCOPE = re.compile(r"/app-steam-app\d+-\d+\.scope")
APP_CGROUP = re.compile(r"/(app-(?!dbus)[^/]+\.(?:scope|service))(?:/|$)")
GAME_COMM = re.compile(r"(\.exe|gamescope.*)$", re.I)
WINE_HELPERS = {"services.exe", "winedevice.exe", "plugplay.exe", "explorer.exe",
                "svchost.exe", "rpcss.exe", "tabtip.exe", "steam.exe", "conhost.exe",
                "xalia.exe", "start.exe"}


def log(message: str) -> None:
    print(message, flush=True)


def read_text(path: Path | str) -> str:
    try:
        return Path(path).read_text(encoding="utf-8", errors="replace").strip()
    except OSError:
        return ""


def run(args: list[str], timeout: float = 6.0) -> tuple[bool, str]:
    try:
        result = subprocess.run(args, capture_output=True, text=True, timeout=timeout, check=False)
    except (OSError, subprocess.TimeoutExpired):
        return False, ""
    return result.returncode == 0, result.stdout


def notify(summary: str, body: str, critical: bool = False) -> None:
    log(f"notify: {summary}: {body}")
    run(["notify-send", "-a", "Battery", "-u", "critical" if critical else "normal",
         "--", summary, body])


# ---------------------------------------------------------------- battery

@dataclass
class Reading:
    cap: int
    status: str
    plugged: bool


def read_battery() -> Reading | None:
    battery = None
    plugged = False
    for node in sorted(POWER.glob("*")):
        kind = read_text(node / "type")
        if read_text(node / "scope") == "Device":
            continue  # mouse or headset battery
        if kind == "Mains" and read_text(node / "online") == "1":
            plugged = True
        elif kind == "Battery" and battery is None:
            battery = node
    if battery is None or read_text(battery / "present") == "0":
        return None
    try:
        cap = int(read_text(battery / "capacity"))
    except ValueError:
        return None
    if not 0 <= cap <= 100:
        return None
    return Reading(cap, read_text(battery / "status"), plugged)


def lower_profile() -> bool:
    ok, current = run(["powerprofilesctl", "get"])
    if ok:
        if current.strip() != "performance":
            return False
        ok, _ = run(["powerprofilesctl", "set", "balanced"])
    elif read_text(PROFILE) == "performance":
        ok, _ = run(["asusctl", "profile", "set", "Balanced"])
    else:
        return False
    log(f"profile Performance -> Balanced: {'ok' if ok else 'failed'}")
    return ok


# ---------------------------------------------------------------- apps

@dataclass
class Proc:
    pid: int
    ppid: int
    comm: str
    ticks: int
    start: int
    cgroup: str


@dataclass
class App:
    name: str
    procs: list[Proc] = field(default_factory=list)
    windows: list[str] = field(default_factory=list)
    cpu: float = 0.0
    gpu: float = 0.0
    vram: int = 0
    game: bool = False

    def heavy(self) -> bool:
        return (self.game or self.cpu >= HEAVY_CPU or self.gpu >= HEAVY_GPU
                or self.vram >= HEAVY_VRAM_MIB)


def read_proc(pid: int) -> Proc | None:
    try:
        base = f"/proc/{pid}"
        if os.stat(base).st_uid != os.getuid():
            return None
        with open(f"{base}/stat", "rb") as fh:
            raw = fh.read().decode("utf-8", "replace")
        left, right = raw.index("("), raw.rindex(")")
        fields = raw[right + 2:].split()
        if fields[0] == "Z":
            return None
        return Proc(pid, int(fields[1]), raw[left + 1:right],
                    int(fields[11]) + int(fields[12]), int(fields[19]),
                    read_text(f"{base}/cgroup"))
    except (OSError, ValueError, IndexError):
        return None


def snapshot() -> dict[int, Proc]:
    procs = {}
    for entry in os.listdir("/proc"):
        if entry.isdigit():
            proc = read_proc(int(entry))
            if proc:
                procs[proc.pid] = proc
    return procs


def cmdline(pid: int) -> list[str]:
    try:
        raw = Path(f"/proc/{pid}/cmdline").read_bytes()
    except OSError:
        return []
    return [part.decode("utf-8", "replace") for part in raw.split(b"\0") if part]


def is_boundary(proc: Proc) -> bool:
    if GAME_SCOPE.search(proc.cgroup):
        return False
    if proc.pid == os.getpid() or proc.comm in BOUNDARY or proc.comm.startswith(BOUNDARY_PREFIX):
        return True
    if proc.comm.startswith("python"):
        return any("/.config/" in arg for arg in cmdline(proc.pid)[:3])
    return False


def no_interrupt(proc: Proc) -> bool:
    names = {proc.comm} | {os.path.basename(arg) for arg in cmdline(proc.pid)[:2]}
    return bool(names & NO_INTERRUPT)


def group_apps(procs: dict[int, Proc]) -> dict[str, App]:
    boundary = {pid for pid, proc in procs.items() if is_boundary(proc)}

    def key(proc: Proc) -> str:
        match = APP_CGROUP.search(proc.cgroup)
        if match:
            return match.group(1)
        root = proc
        while root.ppid in procs and root.ppid not in boundary:
            root = procs[root.ppid]
        match = APP_CGROUP.search(root.cgroup)
        return match.group(1) if match else str(root.pid)

    apps: dict[str, App] = {}
    for pid in sorted(procs):
        proc = procs[pid]
        if pid in boundary:
            continue
        app = apps.setdefault(key(proc), App(proc.comm))
        app.procs.append(proc)
        if GAME_SCOPE.search(proc.cgroup) or (
                GAME_COMM.match(proc.comm) and proc.comm.lower() not in WINE_HELPERS):
            app.game = True
    return {k: a for k, a in apps.items() if not any(no_interrupt(p) for p in a.procs)}


def gpu_engines(pids) -> dict[tuple[int, str], int]:
    """GPU engine time in ns from DRM fdinfo (AMD and other open drivers)."""
    usage: dict[tuple[int, str], int] = {}
    for pid in pids:
        try:
            fds = os.listdir(f"/proc/{pid}/fd")
        except OSError:
            continue
        for fd in fds:
            try:
                if not os.readlink(f"/proc/{pid}/fd/{fd}").startswith("/dev/dri/"):
                    continue
            except OSError:
                continue
            info = read_text(f"/proc/{pid}/fdinfo/{fd}")
            client = re.search(r"drm-client-id:\s*(\d+)", info)
            if not client:
                continue
            total = sum(int(v) for v in re.findall(r"drm-engine-(?:gfx|render|compute|enc|dec|vcn\w*):\s*(\d+) ns", info))
            usage[(pid, client.group(1))] = total
    return usage


def nvidia_usage() -> dict[int, tuple[float, int]]:
    active = any(
        read_text(dev / "vendor") == "0x10de"
        and read_text(dev / "class").startswith("0x03")
        and read_text(dev / "power/runtime_status") == "active"
        for dev in Path("/sys/bus/pci/devices").glob("*")
    )
    if not active:
        return {}
    ok, out = run(["nvidia-smi", "pmon", "-c", "1", "-s", "um"], timeout=8)
    usage: dict[int, tuple[float, int]] = {}
    header: list[str] = []
    for line in out.splitlines() if ok else []:
        cols = line.split()
        if line.startswith("#"):
            if "pid" in cols:
                header = cols[1:]
            continue
        if not header or len(cols) < len(header) - 1:
            continue
        row = dict(zip(header, cols))

        def num(name: str) -> int:
            value = row.get(name, "")
            return int(value) if value.isdigit() else 0

        if num("pid"):
            load = max(num("sm"), num("enc"), num("dec")) / 100
            usage[num("pid")] = (load, num("fb"))
    return usage


def windows() -> list[dict]:
    ok, out = run(["hyprctl", "clients", "-j"])
    try:
        return json.loads(out) if ok else []
    except ValueError:
        return []


def measure_apps() -> list[App]:
    before = snapshot()
    pids = [p.pid for app in group_apps(before).values() for p in app.procs]
    gpu_before = gpu_engines(pids)
    began = time.monotonic()
    nvidia = nvidia_usage()
    time.sleep(max(0.0, SAMPLE_S - (time.monotonic() - began)))
    after = snapshot()
    elapsed = time.monotonic() - began
    apps = group_apps(after)
    gpu_after = gpu_engines(p.pid for app in apps.values() for p in app.procs)
    gpu_by_pid: dict[int, int] = defaultdict(int)
    for (pid, client), ns in gpu_after.items():
        if (pid, client) in gpu_before:
            gpu_by_pid[pid] += max(0, ns - gpu_before[(pid, client)])
    hz = os.sysconf("SC_CLK_TCK")
    owner: dict[int, App] = {}
    for app in apps.values():
        busiest = -1
        for proc in app.procs:
            owner[proc.pid] = app
            old = before.get(proc.pid)
            ticks = proc.ticks - (old.ticks if old and old.start == proc.start else 0)
            app.cpu += ticks / hz / elapsed
            app.gpu += gpu_by_pid[proc.pid] / 1e9 / elapsed
            load, vram = nvidia.get(proc.pid, (0.0, 0))
            app.gpu += load
            app.vram += vram
            if ticks > busiest:
                busiest, app.name = ticks, proc.comm
    for win in windows():
        app = owner.get(win.get("pid"))
        if app and win.get("address"):
            if not app.windows and win.get("class"):
                app.name = win["class"]
            app.windows.append(win["address"])
    return list(apps.values())


def alive(procs: list[Proc]) -> list[Proc]:
    left = []
    for proc in procs:
        now = read_proc(proc.pid)
        if now and now.start == proc.start:
            left.append(proc)
    return left


def wait_gone(procs: list[Proc], seconds: float) -> list[Proc]:
    end = time.monotonic() + seconds
    while (procs := alive(procs)) and time.monotonic() < end:
        time.sleep(0.5)
    return procs


def send(procs: list[Proc], sig: signal.Signals) -> None:
    for proc in alive(procs):
        try:
            os.kill(proc.pid, sig)
        except OSError:
            pass


def close_apps(apps: list[App]) -> None:
    procs = [p for app in apps for p in app.procs]
    for app in apps:
        log(f"closing {app.name}: cpu={app.cpu:.2f} gpu={app.gpu:.2f} "
            f"vram={app.vram} game={app.game} pids={[p.pid for p in app.procs]}")
        if app.windows:
            for address in app.windows:
                run(["hyprctl", "dispatch", f'hl.dsp.window.close({{ window = "address:{address}" }})'])
        else:
            send(app.procs, signal.SIGTERM)
    procs = wait_gone(procs, CLOSE_WAIT_S)
    send(procs, signal.SIGTERM)
    send(wait_gone(procs, TERM_WAIT_S), signal.SIGKILL)


def close_heavy_apps() -> list[str]:
    apps = [app for app in measure_apps() if app.heavy()]
    if apps:
        close_apps(apps)
    return sorted({app.name for app in apps})


# ---------------------------------------------------------------- guard

class Guard:
    def __init__(self, state_path: Path | None = STATE) -> None:
        self.state_path = state_path
        self.fired: set[str] = set()
        self.plugged: bool | None = None
        self.plugged_at = 0.0
        self.peak = 0
        self.drop_since: float | None = None
        self.discharge_since: float | None = None
        self.draining = False
        self.low_point = 0
        self.pending: dict[int, int] = {}
        if state_path:
            try:
                saved = json.loads(read_text(state_path) or "{}")
                self.fired = set(saved.get("fired", []))
                self.plugged = saved.get("plugged")
            except (ValueError, AttributeError):
                pass
            self.resumed = self.plugged is not None
        else:
            self.resumed = False

    def save(self) -> None:
        if self.state_path:
            try:
                self.state_path.write_text(json.dumps({"fired": sorted(self.fired), "plugged": self.plugged}))
            except OSError:
                pass

    def update_drain(self, r: Reading, now: float) -> bool:
        if r.plugged != self.plugged or self.resumed:
            if r.plugged and self.plugged is False:
                self.fired.clear()  # a fresh start on the charger
            self.plugged, self.resumed = r.plugged, False
            self.plugged_at, self.peak = now, r.cap
            self.drop_since = self.discharge_since = None
            self.draining = False
            self.save()
        if not r.plugged:
            return True
        if now - self.plugged_at < PLUG_GRACE_S:
            self.peak = r.cap
            return False
        if r.cap > self.peak or (self.draining and r.cap > self.low_point):
            self.peak = r.cap
            self.drop_since = None
            self.draining = False
        if r.status == "Discharging":
            if self.discharge_since is None:
                self.discharge_since = now
            if now - self.discharge_since >= DISCHARGE_S and not self.draining:
                self.draining, self.low_point = True, r.cap
        else:
            self.discharge_since = None
            if r.status == "Charging" and r.cap >= self.peak:
                self.draining = False
        if r.cap < self.peak:
            if self.drop_since is None:
                self.drop_since = now
            if now - self.drop_since >= DROP_S and not self.draining:
                self.draining, self.low_point = True, r.cap
        else:
            self.drop_since = None
        if self.draining:
            self.low_point = min(self.low_point, r.cap)
        return self.draining

    def confirmed(self, level: int, cap: int) -> bool:
        self.pending[level] = self.pending.get(level, 0) + 1 if cap <= level else 0
        return self.pending[level] >= CONFIRM_POLLS

    def fire(self, *names: str) -> None:
        self.fired.update(names)
        self.save()

    def tick(self, r: Reading, now: float) -> None:
        draining = self.update_drain(r, now)
        stale = {n for n in self.fired if r.cap >= int(n.split(":")[0]) + REARM}
        if stale:
            self.fired -= stale
            self.save()
        due = [level for level in (WARN, LOW, CRITICAL) if self.confirmed(level, r.cap)]
        if not due:
            return
        level = min(due)
        if level == CRITICAL:
            self.critical(r, draining)
        elif draining and str(level) not in self.fired:
            self.fire(str(WARN), str(level))
            self.warn(r, level == LOW)

    def warn(self, r: Reading, critical: bool) -> None:
        if not r.plugged:
            notify("Battery low", f"{r.cap}% left", critical)
            return
        body = f"{r.cap}% left. The charger can't keep up."
        if lower_profile():
            body += " Switched to Balanced."
        notify("Battery draining", body, critical)

    def critical(self, r: Reading, draining: bool) -> None:
        if draining and f"{CRITICAL}:close" not in self.fired:
            self.fire(str(WARN), str(LOW), str(CRITICAL), f"{CRITICAL}:close")
            cause = "The charger can't keep up." if r.plugged else "Plug in now."
            notify("Battery critical", f"{r.cap}% left. {cause} Closing heavy apps.", True)
            lower_profile()
            closed = close_heavy_apps()
            if closed:
                notify("Closed heavy apps", ", ".join(closed), True)
        elif str(CRITICAL) not in self.fired:
            self.fire(str(CRITICAL))
            notify("Battery critical", f"{r.cap}% left. Plugged in.", True)


def status() -> int:
    print(f"battery={read_battery()} profile={read_text(PROFILE)}")
    for app in sorted(measure_apps(), key=lambda a: -a.cpu)[:10]:
        print(f"{'HEAVY' if app.heavy() else 'ok   '} {app.name} cpu={app.cpu:.2f} "
              f"gpu={app.gpu:.2f} vram={app.vram} game={app.game} procs={len(app.procs)}")
    return 0


def main() -> int:
    if "--status" in sys.argv:
        return status()
    guard = Guard()
    while True:
        reading = read_battery()
        if reading:
            try:
                guard.tick(reading, time.monotonic())
            except Exception as exc:  # keep guarding after an unexpected error
                log(f"error: {exc!r}")
        time.sleep(POLL_S)


if __name__ == "__main__":
    raise SystemExit(main())
