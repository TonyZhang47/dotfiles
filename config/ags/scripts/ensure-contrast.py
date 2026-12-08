#!/usr/bin/env python3
"""Lift a matugen scheme so wallpaper colors stay on-hue and text stays readable.

Matugen's base16 ramp from a muted image collapses: accent slots land on the
background, and the terminal's bright yellow (fish quotes, commit messages)
disappears. This keeps each wallpaper hue, then moves lightness until the
pairs below pass. Dark mode keeps surfaces dark so light text on buttons
still works. Light mode keeps surfaces light so dark text still works.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

# Fallback hues when an accent is too gray and the picture has no color to copy.
ROLE_HUE = {
    "base08": 6,
    "base09": 28,
    "base0a": 46,
    "base0b": 148,
    "base0c": 188,
    "base0d": 214,
    "base0e": 318,
    "base0f": 350,
}


def hex_to_rgb(value: str) -> tuple[int, int, int]:
    value = value.strip().lstrip("#")
    return int(value[0:2], 16), int(value[2:4], 16), int(value[4:6], 16)


def rgb_to_hex(r: int, g: int, b: int) -> str:
    return f"#{r:02x}{g:02x}{b:02x}"


def channel(c: float) -> float:
    c = c / 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def rel_lum(value: str) -> float:
    r, g, b = hex_to_rgb(value)
    return 0.2126 * channel(r) + 0.7152 * channel(g) + 0.0722 * channel(b)


def contrast(a: str, b: str) -> float:
    hi, lo = sorted((rel_lum(a), rel_lum(b)), reverse=True)
    return (hi + 0.05) / (lo + 0.05)


def rgb_to_hsl(r: int, g: int, b: int) -> tuple[float, float, float]:
    rf, gf, bf = r / 255, g / 255, b / 255
    mx, mn = max(rf, gf, bf), min(rf, gf, bf)
    l = (mx + mn) / 2
    if mx == mn:
        return 0.0, 0.0, l
    d = mx - mn
    s = d / (2 - mx - mn) if l > 0.5 else d / (mx + mn)
    if mx == rf:
        h = ((gf - bf) / d) % 6
    elif mx == gf:
        h = (bf - rf) / d + 2
    else:
        h = (rf - gf) / d + 4
    return h * 60, s, l


def hsl_to_hex(h: float, s: float, l: float) -> str:
    h = (h % 360) / 360
    s = min(1.0, max(0.0, s))
    l = min(1.0, max(0.0, l))

    def hue(p: float, q: float, t: float) -> float:
        t %= 1
        if t < 1 / 6:
            return p + (q - p) * 6 * t
        if t < 1 / 2:
            return q
        if t < 2 / 3:
            return p + (q - p) * (2 / 3 - t) * 6
        return p

    if s == 0:
        r = g = b = l
    else:
        q = l * (1 + s) if l < 0.5 else l + s - l * s
        p = 2 * l - q
        r = hue(p, q, h + 1 / 3)
        g = hue(p, q, h)
        b = hue(p, q, h - 1 / 3)
    return rgb_to_hex(round(r * 255), round(g * 255), round(b * 255))


def hsl_of(value: str) -> tuple[float, float, float]:
    return rgb_to_hsl(*hex_to_rgb(value))


def lightest(h: float, s: float, against: str, ratio: float, start: float = 0.2) -> str:
    """Lowest lightness at or above start that clears ratio against a darker color."""
    chosen = hsl_to_hex(h, s, 0.92)
    lo, hi = start, 0.94
    for _ in range(24):
        mid = (lo + hi) / 2
        trial = hsl_to_hex(h, s, mid)
        if contrast(trial, against) >= ratio:
            chosen = trial
            hi = mid
        else:
            lo = mid
    return chosen


def darkest_surface(h: float, s: float, bg: str, ratio: float) -> str:
    """Lighten a surface just enough to separate it from the background."""
    chosen = bg
    lo, hi = hsl_of(bg)[2] + 0.01, 0.55
    for _ in range(24):
        mid = (lo + hi) / 2
        trial = hsl_to_hex(h, s, mid)
        if contrast(trial, bg) >= ratio:
            chosen = trial
            hi = mid
        else:
            lo = mid
    return chosen


def slot(data: dict, name: str) -> str:
    return data["base16"][name]["default"]["color"]


def put(data: dict, name: str, value: str) -> None:
    for entry in data["base16"][name].values():
        if isinstance(entry, dict) and "color" in entry:
            entry["color"] = value


def darkest(h: float, s: float, against: str, ratio: float, start: float = 0.45) -> str:
    """Highest lightness at or below start that clears ratio against a lighter color."""
    chosen = hsl_to_hex(h, s, 0.08)
    lo, hi = 0.06, start
    for _ in range(24):
        mid = (lo + hi) / 2
        trial = hsl_to_hex(h, s, mid)
        if contrast(trial, against) >= ratio:
            chosen = trial
            lo = mid
        else:
            hi = mid
    return chosen


def darker_surface(h: float, s: float, bg: str, ratio: float) -> str:
    """Darken a surface just enough to separate it from a light background."""
    bg_l = hsl_of(bg)[2]
    hi = max(0.14, bg_l - 0.01)
    lo = max(0.08, bg_l - 0.45)
    if lo >= hi:
        lo = max(0.06, hi - 0.2)
    chosen = hsl_to_hex(h, s, hi)
    for _ in range(24):
        mid = (lo + hi) / 2
        trial = hsl_to_hex(h, s, mid)
        if contrast(trial, bg) >= ratio:
            chosen = trial
            lo = mid
        else:
            hi = mid
    return chosen


def _median(values: list[float]) -> float | None:
    if len(values) < 8:
        return None
    values = sorted(values)
    return values[len(values) // 2]


def sample_hues(path: Path) -> tuple[float | None, float | None, bool]:
    """Cool and warm hues that actually show up in the wallpaper.

    The third value is false when the picture is grayscale. Matugen still
    invents a saturated seed for those files, and that seed is not a color
    in the picture.
    """
    try:
        from PIL import Image
    except ImportError:
        return None, None, True
    if not path.is_file():
        return None, None, True
    image = Image.open(path).convert("RGB")
    image.thumbnail((120, 80))
    cool: list[float] = []
    warm: list[float] = []
    chromatic = 0
    total = 0
    pixels = image.get_flattened_data() if hasattr(image, "get_flattened_data") else image.getdata()
    for r, g, b in pixels:
        total += 1
        hue, sat, light = rgb_to_hsl(r, g, b)
        if sat >= 0.08 and 0.08 < light < 0.92:
            chromatic += 1
        if sat < 0.22 or light < 0.22 or light > 0.9:
            continue
        if 150 <= hue <= 255:
            cool.append(hue)
        elif hue <= 55:
            warm.append(hue)
        elif hue >= 345:
            warm.append(hue - 360)
    warm_hue = _median(warm)
    if warm_hue is not None and warm_hue < 0:
        warm_hue += 360
    has_color = total > 0 and chromatic / total >= 0.01
    return _median(cool), warm_hue, has_color


def wallpaper_hues(data: dict) -> dict[str, float]:
    """Collapsed accents take their hue from the picture, not a stock rainbow."""
    cool, warm = None, None
    image = data.get("image")
    if isinstance(image, str):
        cool, warm, has_color = sample_hues(Path(image))
        if not has_color:
            return dict(ROLE_HUE)
    if cool is None:
        source = (
            data.get("colors", {})
            .get("source_color", {})
            .get("default", {})
            .get("color")
        )
        if isinstance(source, str):
            hue, sat, _light = hsl_of(source)
            if sat >= 0.12:
                cool = hue
    if cool is None and warm is None:
        return dict(ROLE_HUE)
    if cool is None:
        cool = (warm + 170) % 360
    if warm is None:
        warm = (cool - 170) % 360
    return {
        "base08": (warm - 10) % 360,
        "base09": warm % 360,
        "base0a": (warm + 16) % 360,
        "base0f": (warm - 4) % 360,
        "base0b": (cool - 16) % 360,
        "base0c": cool % 360,
        "base0d": (cool + 14) % 360,
        "base0e": (cool + 26) % 360,
    }


def _search_lightness(color: str, lo: float, hi: float, ok, keep_high: bool) -> str:
    h, s, _l = hsl_of(color)
    chosen = hsl_to_hex(h, s, hi if keep_high else lo)
    for _ in range(24):
        mid = (lo + hi) / 2
        trial = hsl_to_hex(h, s, mid)
        if ok(trial):
            chosen = trial
            if keep_high:
                lo = mid
            else:
                hi = mid
        elif keep_high:
            hi = mid
        else:
            lo = mid
    return chosen


def _text_sample(color: str, lightness: float) -> str:
    """A text color at the edge of what the lift search will actually try."""
    hue, sat, _light = hsl_of(color)
    sat = min(sat if sat > 0.04 else 0.06, 0.2)
    return hsl_to_hex(hue, max(0.04, sat * 0.7), lightness)


def darken_for_light_text(color: str, ratio: float) -> str:
    """Drop a background until the lightest text the lift can emit clears ratio."""
    hue, _sat, light = hsl_of(color)
    if contrast(_text_sample(color, 0.93), color) >= ratio:
        return color

    def ok(trial: str) -> bool:
        return contrast(hsl_to_hex(hue, hsl_of(_text_sample(color, 0.93))[1], 0.93), trial) >= ratio

    return _search_lightness(color, 0.02, light, ok, True)


def lighten_for_dark_text(color: str, ratio: float) -> str:
    """Raise a background until the darkest text the lift can emit clears ratio."""
    hue, _sat, light = hsl_of(color)
    if contrast(_text_sample(color, 0.08), color) >= ratio:
        return color

    def ok(trial: str) -> bool:
        return contrast(hsl_to_hex(hue, hsl_of(_text_sample(color, 0.08))[1], 0.08), trial) >= ratio

    return _search_lightness(color, light, 0.97, ok, False)


def accent_on_light(original: str, hue: float, bg: str, ink: str) -> str:
    h, s, _l = hsl_of(original)
    if s < 0.18:
        h, s = hue, 0.40
    else:
        s = min(0.62, max(s, 0.32))
    # readable on the light bg, and the light label still reads on the accent
    color = darkest(h, s, bg, 5.6, start=0.42)
    guard = 0
    while contrast(ink, color) < 4.8 and guard < 16:
        h, s, l = hsl_of(color)
        color = hsl_to_hex(h, s, max(0.08, l - 0.025))
        guard += 1
    return color


def light_scheme(data: dict) -> bool:
    if "is_dark_mode" in data:
        return not bool(data["is_dark_mode"])
    return rel_lum(slot(data, "base00")) > rel_lum(slot(data, "base07"))


def accent(original: str, hue: float, bg: str, ink: str) -> str:
    h, s, _l = hsl_of(original)
    if s < 0.18:
        h, s = hue, 0.40
    else:
        s = min(0.62, max(s, 0.32))
    # 7:1 washed the flower colors out. 5.6 keeps them.
    color = lightest(h, s, bg, 5.6, start=0.42)
    guard = 0
    while contrast(ink, color) < 4.8 and guard < 16:
        h, s, l = hsl_of(color)
        color = hsl_to_hex(h, s, min(0.9, l + 0.025))
        guard += 1
    return color


def lift_light(data: dict) -> None:
    bg = lighten_for_dark_text(slot(data, "base00"), 8.15)
    bh, bs, _bl = hsl_of(bg)
    ramp_s = min(bs if bs > 0.04 else 0.06, 0.22)
    text_h, text_s, _ = hsl_of(slot(data, "base07"))
    if text_s < 0.06:
        text_h, text_s = bh, ramp_s
    text_s = min(text_s, 0.28)

    put(data, "base00", bg)
    put(data, "base01", darker_surface(bh, ramp_s, bg, 1.28))
    put(data, "base02", darker_surface(bh, ramp_s, bg, 1.55))
    put(data, "base03", darker_surface(bh, ramp_s, bg, 1.9))

    bg_l = hsl_of(bg)[2]
    start = max(0.16, bg_l - 0.08)
    put(data, "base04", darkest(text_h, text_s, bg, 5.2, start))
    put(data, "base05", darkest(text_h, text_s, bg, 6.6, start))
    put(data, "base06", darkest(text_h, text_s, bg, 7.2, start))
    put(data, "base07", darkest(text_h, max(0.04, text_s * 0.7), bg, 8.0, start))

    color = slot(data, "base04")
    h, s, l = hsl_of(color)
    guard = 0
    while contrast(color, slot(data, "base01")) < 4.6 and guard < 16:
        l = max(0.08, l - 0.015)
        color = hsl_to_hex(h, s, l)
        guard += 1
    put(data, "base04", color)
    for prev, nxt in (("base04", "base05"), ("base05", "base06"), ("base06", "base07")):
        if rel_lum(slot(data, nxt)) <= rel_lum(slot(data, prev)) - 0.03:
            continue
        h, s, l = hsl_of(slot(data, nxt))
        put(data, nxt, hsl_to_hex(h, s, max(0.06, hsl_of(slot(data, prev))[2] - 0.045)))

    fg = slot(data, "base07")
    surface = slot(data, "base03")
    h, s, l = hsl_of(surface)
    guard = 0
    while contrast(fg, surface) < 4.5 and guard < 20:
        l = min(hsl_of(bg)[2], l + 0.02)
        surface = hsl_to_hex(h, s, l)
        guard += 1
    put(data, "base03", surface)

    ink = slot(data, "base00")
    for name, hue in wallpaper_hues(data).items():
        put(data, name, accent_on_light(slot(data, name), hue, bg, ink))

    spreads = {"base0a": 0.0, "base0d": 0.06, "base0e": 0.11, "base0b": 0.03}
    for name, extra in spreads.items():
        h, s, l = hsl_of(slot(data, name))
        nudged = hsl_to_hex(h, s, max(0.08, l - extra))
        if contrast(ink, nudged) >= 4.8 and contrast(nudged, bg) >= 5.6:
            put(data, name, nudged)

    used = {bg}
    for name in [
        "base01", "base02", "base03", "base04", "base05", "base06", "base07",
        "base08", "base09", "base0a", "base0b", "base0c", "base0d", "base0e", "base0f",
    ]:
        color = slot(data, name)
        guard = 0
        while color in used and guard < 12:
            h, s, l = hsl_of(color)
            color = hsl_to_hex(h, s, max(0.05, l - 0.015))
            guard += 1
        put(data, name, color)
        used.add(color)


def lift(data: dict) -> None:
    if light_scheme(data):
        lift_light(data)
        return
    # A gray or 1-bit picture comes back with a mid-gray background. White
    # text cannot reach the ratios below until that background is darkened.
    bg = darken_for_light_text(slot(data, "base00"), 8.15)
    bh, bs, _bl = hsl_of(bg)
    # tint the grays, don't let them go neon
    ramp_s = min(bs if bs > 0.04 else 0.06, 0.22)
    text_h, text_s, _ = hsl_of(slot(data, "base07"))
    if text_s < 0.06:
        text_h, text_s = bh, ramp_s
    text_s = min(text_s, 0.28)

    put(data, "base00", bg)
    put(data, "base01", darkest_surface(bh, ramp_s, bg, 1.28))
    put(data, "base02", darkest_surface(bh, ramp_s, bg, 1.55))
    put(data, "base03", darkest_surface(bh, ramp_s, bg, 1.9))

    base04 = lightest(text_h, text_s, bg, 5.2)
    base05 = lightest(text_h, text_s, bg, 6.6)
    base06 = lightest(text_h, text_s, bg, 7.2)
    base07 = lightest(text_h, max(0.04, text_s * 0.7), bg, 8.0)
    put(data, "base04", base04)
    put(data, "base05", base05)
    put(data, "base06", base06)
    put(data, "base07", base07)

    # muted text sits on the raised surface too
    color = slot(data, "base04")
    h, s, l = hsl_of(color)
    guard = 0
    while contrast(color, slot(data, "base01")) < 4.6 and guard < 16:
        l = min(0.9, l + 0.015)
        color = hsl_to_hex(h, s, l)
        guard += 1
    put(data, "base04", color)
    for prev, nxt in (("base04", "base05"), ("base05", "base06"), ("base06", "base07")):
        if rel_lum(slot(data, nxt)) >= rel_lum(slot(data, prev)) + 0.03:
            continue
        h, s, l = hsl_of(slot(data, nxt))
        put(data, nxt, hsl_to_hex(h, s, min(0.92, hsl_of(slot(data, prev))[2] + 0.045)))

    # selected rows are base07 on base03
    fg = slot(data, "base07")
    surface = slot(data, "base03")
    h, s, l = hsl_of(surface)
    guard = 0
    while contrast(fg, surface) < 4.5 and guard < 20:
        l = max(hsl_of(bg)[2], l - 0.02)
        surface = hsl_to_hex(h, s, l)
        guard += 1
    put(data, "base03", surface)

    ink = slot(data, "base00")
    for name, hue in wallpaper_hues(data).items():
        put(data, name, accent(slot(data, name), hue, bg, ink))

    # spread the prompt pills so the chevrons between them show
    spreads = {"base0a": 0.0, "base0d": 0.06, "base0e": 0.11, "base0b": 0.03}
    for name, extra in spreads.items():
        h, s, l = hsl_of(slot(data, name))
        nudged = hsl_to_hex(h, s, min(0.9, l + extra))
        if contrast(ink, nudged) >= 4.8 and contrast(nudged, bg) >= 5.6:
            put(data, name, nudged)

    # two roles on the same hex break the global replace
    used = {bg}
    for name in [
        "base01", "base02", "base03", "base04", "base05", "base06", "base07",
        "base08", "base09", "base0a", "base0b", "base0c", "base0d", "base0e", "base0f",
    ]:
        color = slot(data, name)
        guard = 0
        while color in used and guard < 12:
            h, s, l = hsl_of(color)
            color = hsl_to_hex(h, s, min(0.94, l + 0.015))
            guard += 1
        put(data, name, color)
        used.add(color)


def check(data: dict) -> list[str]:
    bg = slot(data, "base00")
    ink = bg
    problems = []
    need = {
        "base04": 5.0,
        "base05": 6.4,
        "base06": 7.0,
        "base07": 7.5,
    }
    for name, ratio in need.items():
        got = contrast(slot(data, name), bg)
        if got < ratio:
            problems.append(f"{name} on background is {got:.2f}:1, need {ratio}")
    fg = slot(data, "base07")
    for name in ("base01", "base02", "base03"):
        got = contrast(fg, slot(data, name))
        if got < 4.5:
            problems.append(f"text on {name} is {got:.2f}:1, need 4.5")
    for name in ROLE_HUE:
        color = slot(data, name)
        on_bg = contrast(color, bg)
        ink_on = contrast(ink, color)
        if on_bg < 5.3:
            problems.append(f"{name} on background is {on_bg:.2f}:1, need 5.3")
        if ink_on < 4.5:
            problems.append(f"text on {name} is {ink_on:.2f}:1, need 4.5")
    if contrast(slot(data, "base04"), slot(data, "base01")) < 4.5:
        problems.append("muted text on base01 is below 4.5:1")
    return problems


def main() -> None:
    path = Path(sys.argv[1])
    data = json.loads(path.read_text(encoding="utf-8"))
    lift(data)
    problems = check(data)
    path.write_text(json.dumps(data), encoding="utf-8")
    if problems:
        print("\n".join(problems), file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
