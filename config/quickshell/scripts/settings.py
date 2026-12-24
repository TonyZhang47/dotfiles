#!/usr/bin/env python3
"""Read and write ~/.config/hypr/settings.lua, then apply it live."""

import json
import re
import subprocess
import sys
from pathlib import Path

HOME = Path.home()
PATH_LUA = HOME / ".config/hypr/settings.lua"
WARM = HOME / ".config/hypr/warm-light"
PREVIEW = HOME / ".config/hypr/scripts/wallpaper-transition.sh"
CURRENT = HOME / ".config/wallpapers/.current"

TRANSITIONS = {"fade", "grow", "outer", "center", "wipe", "wave", "slide", "random"}

DEFAULTS = {
    "gaps_in": 9,
    "gaps_out": 18,
    "rounding": 14,
    "border_size": 0,
    "blur": True,
    "blur_size": 5,
    "blur_passes": 2,
    "animations": True,
    "shadow": True,
    "cursor_size": 20,
    "repeat_rate": 25,
    "repeat_delay": 300,
    "sensitivity": 1.0,
    "kb_variant": "dvorak",
    "accel_profile": "flat",
    "natural_scroll": False,
    "tap_to_click": True,
    "scroll_factor": 0.7,
    "vrr": 0,
    "night_temp": 3500,
    "wallpaper_transition": "random",
    "wallpaper_duration": 1.8,
    "idle_dim": 60,
    "idle_lock": 300,
    "idle_sleep": 1800,
    "monitor_mode": "preferred",
    "monitor_scale": 1.0,
    "monitor_rate": 60,
}

LAYOUTS = {"", "dvorak", "colemak"}
PROFILES = {"flat", "adaptive"}
IDLE_CONF = HOME / ".config/hypr/hypridle.conf"


def clamp(value, low, high, fallback):
    try:
        number = float(value)
    except (TypeError, ValueError):
        return fallback
    return max(low, min(high, number))


def as_bool(value, fallback):
    if isinstance(value, bool):
        return value
    if isinstance(value, str):
        if value.lower() in {"true", "1", "yes", "on"}:
            return True
        if value.lower() in {"false", "0", "no", "off"}:
            return False
    return fallback


def normalize(raw):
    src = raw if isinstance(raw, dict) else {}
    transition = str(src.get("wallpaper_transition", DEFAULTS["wallpaper_transition"]))
    if transition not in TRANSITIONS:
        transition = DEFAULTS["wallpaper_transition"]
    vrr = int(clamp(src.get("vrr", DEFAULTS["vrr"]), 0, 2, DEFAULTS["vrr"]))
    variant = str(src.get("kb_variant", DEFAULTS["kb_variant"]))
    if variant not in LAYOUTS:
        variant = DEFAULTS["kb_variant"]
    accel = str(src.get("accel_profile", DEFAULTS["accel_profile"]))
    if accel not in PROFILES:
        accel = DEFAULTS["accel_profile"]
    dim = int(clamp(src.get("idle_dim"), 20, 600, DEFAULTS["idle_dim"]))
    lock = int(clamp(src.get("idle_lock"), 60, 3600, DEFAULTS["idle_lock"]))
    sleep = int(clamp(src.get("idle_sleep"), 120, 14400, DEFAULTS["idle_sleep"]))
    lock = max(lock, dim + 15)
    sleep = max(sleep, lock + 60)
    return {
        "gaps_in": int(clamp(src.get("gaps_in"), 0, 40, DEFAULTS["gaps_in"])),
        "gaps_out": int(clamp(src.get("gaps_out"), 0, 80, DEFAULTS["gaps_out"])),
        "rounding": int(clamp(src.get("rounding"), 0, 40, DEFAULTS["rounding"])),
        "border_size": int(clamp(src.get("border_size"), 0, 12, DEFAULTS["border_size"])),
        "blur": as_bool(src.get("blur"), DEFAULTS["blur"]),
        "blur_size": int(clamp(src.get("blur_size"), 1, 20, DEFAULTS["blur_size"])),
        "blur_passes": int(clamp(src.get("blur_passes"), 1, 4, DEFAULTS["blur_passes"])),
        "animations": as_bool(src.get("animations"), DEFAULTS["animations"]),
        "shadow": as_bool(src.get("shadow"), DEFAULTS["shadow"]),
        "cursor_size": int(clamp(src.get("cursor_size"), 12, 48, DEFAULTS["cursor_size"])),
        "repeat_rate": int(clamp(src.get("repeat_rate"), 5, 100, DEFAULTS["repeat_rate"])),
        "repeat_delay": int(clamp(src.get("repeat_delay"), 100, 1000, DEFAULTS["repeat_delay"])),
        "sensitivity": round(clamp(src.get("sensitivity"), -1, 1, DEFAULTS["sensitivity"]), 2),
        "kb_variant": variant,
        "accel_profile": accel,
        "natural_scroll": as_bool(src.get("natural_scroll"), DEFAULTS["natural_scroll"]),
        "tap_to_click": as_bool(src.get("tap_to_click"), DEFAULTS["tap_to_click"]),
        "scroll_factor": round(clamp(src.get("scroll_factor"), 0.05, 2, DEFAULTS["scroll_factor"]), 2),
        "vrr": vrr,
        "night_temp": int(round(clamp(src.get("night_temp"), 2500, 6500, DEFAULTS["night_temp"]) / 50) * 50),
        "wallpaper_transition": transition,
        "wallpaper_duration": round(clamp(src.get("wallpaper_duration"), 0.4, 4, DEFAULTS["wallpaper_duration"]), 1),
        "idle_dim": dim,
        "idle_lock": lock,
        "idle_sleep": sleep,
        "monitor_mode": monitor_mode(src.get("monitor_mode", DEFAULTS["monitor_mode"])),
        "monitor_scale": round(clamp(src.get("monitor_scale"), 1, 3, DEFAULTS["monitor_scale"]), 2),
        "monitor_rate": int(clamp(src.get("monitor_rate"), 30, 360, DEFAULTS["monitor_rate"])),
    }


def monitor_mode(value):
    text = str(value or "")
    return text if re.fullmatch(r"\d+x\d+", text) else DEFAULTS["monitor_mode"]


def lua_value(key, value):
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, str):
        return json.dumps(value)
    if key in {"sensitivity", "wallpaper_duration", "monitor_scale", "scroll_factor"}:
        digits = 1 if key == "wallpaper_duration" else 2
        return f"{value:.{digits}f}"
    return str(value)


def read_lua():
    if not PATH_LUA.is_file():
        return dict(DEFAULTS)
    text = PATH_LUA.read_text(encoding="utf-8")
    found = {}
    for line in text.splitlines():
        line = line.split("--", 1)[0].strip().rstrip(",")
        if "=" not in line or line.startswith("return"):
            continue
        key, value = (part.strip() for part in line.split("=", 1))
        if value in {"true", "false"}:
            found[key] = value == "true"
        elif value.startswith('"'):
            try:
                found[key] = json.loads(value)
            except json.JSONDecodeError:
                found[key] = value.strip('"')
        else:
            try:
                found[key] = float(value) if "." in value else int(value)
            except ValueError:
                continue
    return normalize(found)


def write_lua(data):
    lines = [
        "-- Written by the settings window (Super+Shift+,).",
        "-- hyprland.lua reads this on every config load.",
        "return {",
    ]
    for key in DEFAULTS:
        lines.append(f"    {key} = {lua_value(key, data[key])},")
    lines.append("}")
    lines.append("")
    tmp = PATH_LUA.with_suffix(".lua.tmp")
    tmp.write_text("\n".join(lines), encoding="utf-8")
    tmp.replace(PATH_LUA)


def hypr(*args):
    subprocess.run(["hyprctl", *args], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def lua_bool(value):
    return "true" if value else "false"


def apply(data, prev=None):
    prev = prev or data
    script = "\n".join(
        [
            "hl.config({",
            "  general = {",
            f"    gaps_in = {data['gaps_in']},",
            f"    gaps_out = {data['gaps_out']},",
            f"    float_gaps = {data['gaps_out']},",
            f"    border_size = {data['border_size']},",
            "  },",
            "  decoration = {",
            f"    rounding = {data['rounding']},",
            "    blur = {",
            f"      enabled = {lua_bool(data['blur'])},",
            f"      size = {data['blur_size']},",
            f"      passes = {data['blur_passes']},",
            "    },",
            "    shadow = {",
            f"      enabled = {lua_bool(data['shadow'])},",
            "    },",
            "  },",
            "  animations = {",
            f"    enabled = {lua_bool(data['animations'])},",
            "  },",
            "  input = {",
            '    kb_layout = "us",',
            f"    kb_variant = {json.dumps(data['kb_variant'])},",
            f"    repeat_rate = {data['repeat_rate']},",
            f"    repeat_delay = {data['repeat_delay']},",
            f"    sensitivity = {data['sensitivity']:.2f},",
            f"    accel_profile = {json.dumps(data['accel_profile'])},",
            "    touchpad = {",
            f"      natural_scroll = {lua_bool(data['natural_scroll'])},",
            f"      scroll_factor = {data['scroll_factor']:.2f},",
            f"      tap_to_click = {lua_bool(data['tap_to_click'])},",
            "    },",
            "  },",
            "  misc = {",
            f"    vrr = {data['vrr']},",
            "  },",
            "})",
        ]
    )
    hypr("eval", script)
    if int(prev.get("cursor_size", -1)) != int(data["cursor_size"]):
        hypr("setcursor", "Bibata-Modern-Ice", str(data["cursor_size"]))
        subprocess.run(
            ["gsettings", "set", "org.gnome.desktop.interface", "cursor-size", str(data["cursor_size"])],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
    if any(prev.get(key) != data[key] for key in ("idle_dim", "idle_lock", "idle_sleep")):
        write_idle(data)
        restart_idle_if_full()
    warm = "on"
    if WARM.is_file():
        warm = WARM.read_text(encoding="utf-8").strip() or "on"
    if warm != "off":
        hypr("hyprsunset", "temperature", str(data["night_temp"]))


def write_idle(data):
    if not IDLE_CONF.is_file():
        return
    text = IDLE_CONF.read_text(encoding="utf-8")
    dim = int(data["idle_dim"])
    lock = int(data["idle_lock"])
    sleep = int(data["idle_sleep"])
    screen_off = min(sleep - 1, lock + 30)

    def replace(marker, seconds, source):
        pattern = rf"(listener \{{[^{{}}]*?timeout = )\d+([^{{}}]*?{re.escape(marker)})"
        return re.sub(pattern, rf"\g<1>{int(seconds)}\2", source, count=1, flags=re.S)

    updated = text
    updated = replace("idle-dim.sh", dim, updated)
    updated = replace("loginctl lock-session", lock, updated)
    updated = replace("dpms", screen_off, updated)
    updated = replace("systemctl suspend", sleep, updated)
    if updated != text:
        tmp = IDLE_CONF.with_suffix(".conf.tmp")
        tmp.write_text(updated, encoding="utf-8")
        tmp.replace(IDLE_CONF)


def restart_idle_if_full():
    try:
        listed = subprocess.check_output(["pgrep", "-a", "-x", "hypridle"], text=True)
    except (OSError, subprocess.CalledProcessError):
        return
    if str(IDLE_CONF) not in listed:
        return
    subprocess.run(["pkill", "-x", "hypridle"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    subprocess.Popen(
        ["hypridle", "-c", str(IDLE_CONF)],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        start_new_session=True,
    )


def preview():
    if not CURRENT.is_file():
        return
    image = CURRENT.read_text(encoding="utf-8").strip().splitlines()[:1]
    if not image or not Path(image[0]).is_file():
        return
    subprocess.run([str(PREVIEW), image[0]], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def monitors():
    try:
        raw = subprocess.check_output(["hyprctl", "monitors", "-j"], text=True)
        items = json.loads(raw)
    except (OSError, subprocess.CalledProcessError, json.JSONDecodeError):
        print("[]")
        return
    out = []
    for item in items:
        modes = []
        for mode in item.get("availableModes") or []:
            body = str(mode).replace("Hz", "")
            if "@" not in body:
                continue
            res, rate = body.split("@", 1)
            try:
                hz = int(round(float(rate)))
            except ValueError:
                continue
            modes.append({"res": res, "rate": hz})
        width = int(item.get("width") or 0)
        height = int(item.get("height") or 0)
        out.append(
            {
                "name": item.get("name") or "",
                "model": item.get("model") or item.get("description") or "",
                "res": f"{width}x{height}",
                "rate": int(round(float(item.get("refreshRate") or 60))),
                "scale": round(float(item.get("scale") or 1), 2),
                "modes": modes,
            }
        )
    print(json.dumps(out))


def apply_display(name, res, rate, scale):
    if not re.fullmatch(r"[A-Za-z0-9_.-]+", name):
        raise SystemExit("bad monitor name")
    res = monitor_mode(res)
    rate_i = int(clamp(rate, 30, 360, 60))
    scale_f = round(clamp(scale, 1, 3, 1), 2)
    data = read_lua()
    data["monitor_mode"] = res
    data["monitor_rate"] = rate_i
    data["monitor_scale"] = scale_f
    data = normalize(data)
    write_lua(data)
    position = "0x0" if name.startswith("eDP") else "auto"
    expr = (
        "hl.monitor({ output = "
        + json.dumps(name)
        + f', mode = "{res}@{rate_i}", position = "{position}", scale = {scale_f:.2f} }})'
    )
    hypr("eval", expr)


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else "get"
    if cmd == "get":
        print(json.dumps(read_lua()))
        return
    if cmd == "monitors":
        monitors()
        return
    if cmd == "display":
        apply_display(sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5])
        return
    if cmd != "set":
        raise SystemExit("usage: settings.py get | set <json> [--preview] | monitors | display")
    prev = read_lua()
    data = normalize({**prev, **json.loads(sys.argv[2])})
    write_lua(data)
    apply(data, prev)
    if "--preview" in sys.argv[3:]:
        preview()


if __name__ == "__main__":
    main()
