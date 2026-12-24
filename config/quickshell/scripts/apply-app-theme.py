#!/usr/bin/env python3
"""Merge wallpaper colors into apps that store theme data as JSON/TOML/conf."""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

HOME = Path.home()
RICE = HOME / ".config/rice"


def load_json(path: Path, default):
    if not path.is_file():
        return default
    text = path.read_text(encoding="utf-8").lstrip("\ufeff")
    if not text.strip():
        return default
    return json.loads(text)


def dump_json(path: Path, data) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")


def hex_to_rgb(value: str) -> tuple[int, int, int]:
    value = value.strip().lstrip("#")
    return int(value[0:2], 16), int(value[2:4], 16), int(value[4:6], 16)


def rgba(value: str, alpha: float) -> str:
    r, g, b = hex_to_rgb(value)
    return f"rgba({r}, {g}, {b}, {alpha})"


def colors() -> dict[str, str]:
    env = {}
    path = RICE / "colors.env"
    if path.is_file():
        for line in path.read_text(encoding="utf-8").splitlines():
            if "=" in line and not line.startswith("#"):
                key, val = line.split("=", 1)
                env[key.strip()] = val.strip()
    return env


def merge_vscode() -> None:
    overlay = load_json(RICE / "vscode-colors.json", {})
    if not overlay:
        return
    for rel in (
        "Cursor/User/settings.json",
        "Code - OSS/User/settings.json",
        "Code/User/settings.json",
    ):
        path = HOME / ".config" / rel
        if not path.parent.is_dir():
            continue
        data = load_json(path, {})
        if not isinstance(data, dict):
            continue
        data["workbench.colorCustomizations"] = overlay
        data["window.autoDetectColorScheme"] = False
        try:
            light = (RICE / "color-mode").read_text(encoding="utf-8").strip() == "light"
        except OSError:
            light = False
        data["workbench.colorTheme"] = "Default Light Modern" if light else "Default Dark Modern"
        data["workbench.preferredLightColorTheme"] = "Default Light Modern"
        data["workbench.preferredDarkColorTheme"] = "Default Dark Modern"
        # otherwise the terminal remaps dim colors itself
        data["terminal.integrated.minimumContrastRatio"] = 4.5
        dump_json(path, data)


def merge_fastfetch() -> None:
    color = load_json(RICE / "fastfetch-color.json", {})
    if not color:
        return
    # banner name stays on the mauve
    banner = dict(color)
    magenta = colors().get("RICE_MAGENTA")
    if magenta:
        banner["title"] = magenta
    peach = colors().get("RICE_ORANGE")
    for path, palette in (
        (HOME / ".config/fastfetch/config.jsonc", banner),
        (HOME / ".config/fastfetch/specs.jsonc", color),
    ):
        if not path.is_file():
            continue
        raw = path.read_text(encoding="utf-8")
        # jsonc
        stripped = re.sub(r"^\s*//.*$", "", raw, flags=re.M)
        data = json.loads(stripped)
        display = data.setdefault("display", {})
        display["color"] = palette
        logo = data.setdefault("logo", {})
        if isinstance(logo, dict) and logo.get("type") != "none":
            logo_color = logo.get("color")
            if not isinstance(logo_color, dict):
                logo_color = {}
            # cat ink matches the banner
            ink = colors().get("RICE_FG") or peach
            if ink:
                logo_color["1"] = ink
                logo["color"] = logo_color
        dump_json(path, data)


def merge_heroic() -> None:
    path = HOME / ".config/heroic/config.json"
    if not path.is_file():
        return
    data = load_json(path, {})
    if not isinstance(data, dict):
        return
    settings = data.setdefault("defaultSettings", {})
    if isinstance(settings, dict):
        settings["theme"] = "rice"
        settings["defaultCustomTheme"] = "rice"
    dump_json(path, data)


def merge_kde() -> None:
    """KDE apps read kdeglobals, which used to stay on an older palette."""
    c = colors()
    needed = (
        "RICE_BG",
        "RICE_BG2",
        "RICE_BG3",
        "RICE_BORDER",
        "RICE_MUTED",
        "RICE_ACCENT",
        "RICE_FG",
        "RICE_ERR",
        "RICE_YELLOW",
        "RICE_GREEN",
        "RICE_BLUE",
        "RICE_MAGENTA",
    )
    if not all(c.get(key) for key in needed):
        return

    def rgb(key: str) -> str:
        r, g, b = hex_to_rgb(c[key])
        return f"{r},{g},{b}"

    bg, bg2, bg3 = rgb("RICE_BG"), rgb("RICE_BG2"), rgb("RICE_BG3")
    border, muted, accent = rgb("RICE_BORDER"), rgb("RICE_MUTED"), rgb("RICE_ACCENT")
    fg, err, yellow = rgb("RICE_FG"), rgb("RICE_ERR"), rgb("RICE_YELLOW")
    green, blue, magenta = rgb("RICE_GREEN"), rgb("RICE_BLUE"), rgb("RICE_MAGENTA")

    def group(title: str, normal: str, alternate: str, ink: str, inactive: str, deco: str, active: str) -> str:
        return "\n".join(
            (
                f"[{title}]",
                f"BackgroundAlternate={alternate}",
                f"BackgroundNormal={normal}",
                f"DecorationFocus={deco}",
                f"DecorationHover={deco}",
                f"ForegroundActive={active}",
                f"ForegroundInactive={inactive}",
                f"ForegroundLink={blue}",
                f"ForegroundNegative={err}",
                f"ForegroundNeutral={yellow}",
                f"ForegroundNormal={ink}",
                f"ForegroundPositive={green}",
                f"ForegroundVisited={magenta}",
            )
        )

    body = "\n\n".join(
        (
            "[KDE]\ncontrast=4",
            "[General]\nColorScheme=rice\nName=rice",
            "\n".join(
                (
                    "[ColorEffects:Disabled]",
                    f"Color={bg3}",
                    "ColorAmount=0",
                    "ColorEffect=0",
                    "ContrastAmount=0.65",
                    "ContrastEffect=1",
                    "IntensityAmount=0.1",
                    "IntensityEffect=2",
                )
            ),
            "\n".join(
                (
                    "[ColorEffects:Inactive]",
                    "ChangeSelectionColor=true",
                    f"Color={bg3}",
                    "ColorAmount=0",
                    "ColorEffect=2",
                    "ContrastAmount=0.1",
                    "ContrastEffect=2",
                    "Enable=false",
                    "IntensityAmount=0",
                    "IntensityEffect=0",
                )
            ),
            group("Colors:Button", bg2, bg3, fg, muted, accent, accent),
            group("Colors:Complementary", bg, bg2, fg, muted, accent, accent),
            group("Colors:Header", bg, bg2, fg, muted, accent, accent),
            group("Colors:Header][Inactive", bg, bg2, muted, muted, accent, accent),
            group("Colors:Selection", border, bg3, fg, fg, accent, fg),
            group("Colors:Tooltip", bg2, bg3, fg, muted, accent, accent),
            group("Colors:View", bg2, bg3, fg, muted, border, accent),
            group("Colors:Window", bg, bg2, fg, muted, accent, accent),
            "\n".join(
                (
                    "[WM]",
                    f"activeBackground={border}",
                    f"activeBlend={bg}",
                    f"activeForeground={fg}",
                    f"inactiveBackground={bg}",
                    f"inactiveBlend={muted}",
                    f"inactiveForeground={muted}",
                )
            ),
        )
    )
    (HOME / ".config/kdeglobals").write_text(body + "\n", encoding="utf-8")


def merge_discord() -> None:
    """The Discord splash is a separate color from the wallpaper palette."""
    bg = colors().get("RICE_BG")
    path = HOME / ".config/discord/settings.json"
    if not bg or not path.is_file():
        return
    text = path.read_text(encoding="utf-8")
    updated = re.sub(
        r'("BACKGROUND_COLOR"\s*:\s*")#[0-9A-Fa-f]+(")',
        rf"\1{bg}\2",
        text,
        count=1,
    )
    if updated != text:
        path.write_text(updated, encoding="utf-8")


def merge_bottom() -> None:
    src = RICE / "bottom-colors.toml"
    dest = HOME / ".config/bottom/bottom.toml"
    if not src.is_file() or not dest.is_file():
        return
    body = dest.read_text(encoding="utf-8")
    colors = src.read_text(encoding="utf-8").strip() + "\n"
    block = "# BEGIN RICE COLORS\n" + colors + "# END RICE COLORS\n"
    if "# BEGIN RICE COLORS" in body:
        body = re.sub(
            r"# BEGIN RICE COLORS\n.*?# END RICE COLORS\n",
            block,
            body,
            flags=re.S,
        )
    else:
        # Drop a leftover uncommented [colors] if we added one earlier.
        body = re.sub(r"\n\[colors\]\n(?:[^\[]*\n)*", "\n", body)
        body = body.rstrip() + "\n\n" + block
    dest.write_text(body, encoding="utf-8")


def patch_fish() -> None:
    """Syntax colors that are pinned off the ANSI names still follow the wallpaper."""
    c = colors()
    orange, yellow, magenta = c.get("RICE_ORANGE"), c.get("RICE_YELLOW"), c.get("RICE_MAGENTA")
    if not all((orange, yellow, magenta)):
        return
    path = HOME / ".config/fish/config.fish"
    if not path.is_file():
        return
    orange, yellow, magenta = orange.lstrip("#"), yellow.lstrip("#"), magenta.lstrip("#")
    text = path.read_text(encoding="utf-8")
    swaps = {
        "fish_color_param": orange,
        "fish_color_valid_path": f"--underline {orange}",
        "fish_color_redirection": magenta,
        "fish_color_end": yellow,
        "fish_color_escape": magenta,
    }
    for name, value in swaps.items():
        text = re.sub(
            rf"^(set -g {name} ).*$",
            rf"\g<1>{value}",
            text,
            flags=re.M,
        )
    path.write_text(text, encoding="utf-8")


def patch_starship() -> None:
    c = colors()
    needed = ("RICE_YELLOW", "RICE_ERR", "RICE_ORANGE", "RICE_GREEN")
    if not all(c.get(key) for key in needed):
        return
    path = HOME / ".config/starship.toml"
    if not path.is_file():
        return
    text = path.read_text(encoding="utf-8")
    roles = {
        "gold": c["RICE_YELLOW"],
        "red": c["RICE_ERR"],
        "tan": c["RICE_ORANGE"],
        "green": c["RICE_GREEN"],
    }
    if 'palette = "rice"' not in text:
        text = text.replace(
            'add_newline = true\n',
            'add_newline = true\npalette = "rice"\n',
            1,
        )
    block = "[palettes.rice]\n" + "\n".join(f'{name} = "{hex_}"' for name, hex_ in roles.items()) + "\n"
    if "[palettes.rice]" in text:
        text = re.sub(r"\[palettes\.rice\]\n(?:[^\[]*\n)*", block, text)
    else:
        text = text.rstrip() + "\n\n" + block
    named = {
        "#e3a054": "gold",
        "#ca9460": "tan",
        "#e98276": "red",
        "#b3c68b": "green",
        "#df913a": "tan",
        "#e09541": "tan",
        "#a1b86f": "green",
    }
    for hex_, name in named.items():
        text = text.replace(f"bold {hex_}", f"bold {name}")
    path.write_text(text, encoding="utf-8")


def current_wallpaper_still() -> str:
    state = HOME / ".config/wallpapers/.current"
    if not state.is_file():
        return ""
    raw = state.read_text(encoding="utf-8").strip()
    if not raw:
        return ""
    path = Path(raw)
    if path.suffix.lower() in {".mp4", ".webm", ".mkv", ".mov", ".gif"}:
        preview = path.with_name(f"preview-{path.stem}.jpg")
        if preview.is_file():
            return str(preview)
    return str(path) if path.is_file() else ""


def patch_hyprlock() -> None:
    c = colors()
    dest = HOME / ".config/hypr/hyprlock.conf"
    if not c or not dest.is_file():
        return
    fg, bg, accent, err = c.get("RICE_FG"), c.get("RICE_BG"), c.get("RICE_ACCENT"), c.get("RICE_ERR")
    if not all((fg, bg, accent, err)):
        return
    text = dest.read_text(encoding="utf-8")
    still = current_wallpaper_still()
    if still:
        text = re.sub(r"^    path = .*", f"    path = {still}", text, count=1, flags=re.M)
    # day caption, military clock, date, track
    label_alphas = [0.70, 0.96, 0.58, 0.72]
    idx = 0

    def next_label(match: re.Match[str]) -> str:
        nonlocal idx
        alpha = label_alphas[min(idx, len(label_alphas) - 1)]
        idx += 1
        # keep the indent or the next replace misses and the clock stays old
        indent = match.group(1) or "    "
        return f"{indent}color = {rgba(fg, alpha)}"

    text = re.sub(r"^([ \t]*)color = rgba\([^)]+\)$", next_label, text, flags=re.M)
    replacements = {
        r"^    outer_color = rgba\([^)]+\)$": f"    outer_color = {rgba(fg, 0.28)}",
        r"^    inner_color = rgba\([^)]+\)$": f"    inner_color = {rgba(bg, 0.42)}",
        r"^    font_color = rgba\([^)]+\)$": f"    font_color = {rgba(fg, 1.0)}",
        r"^    check_color = rgba\([^)]+\)$": f"    check_color = {rgba(accent, 0.85)}",
        r"^    fail_color = rgba\([^)]+\)$": f"    fail_color = {rgba(err, 0.9)}",
    }
    for pat, val in replacements.items():
        text = re.sub(pat, val, text, flags=re.M)
    text = re.sub(
        r'placeholder_text = <span foreground="##[0-9A-Fa-f]+">',
        f'placeholder_text = <span foreground="##{fg.lstrip("#")}">',
        text,
    )
    dest.write_text(text, encoding="utf-8")


def ensure_mpv_include() -> None:
    path = HOME / ".config/mpv/mpv.conf"
    path.parent.mkdir(parents=True, exist_ok=True)
    line = 'include="~~/colors.conf"\n'
    if not path.is_file():
        path.write_text(line, encoding="utf-8")
        return
    text = path.read_text(encoding="utf-8")
    if "colors.conf" not in text:
        path.write_text(line + text, encoding="utf-8")


def ensure_btop_theme() -> None:
    path = HOME / ".config/btop/btop.conf"
    if not path.is_file():
        return
    text = path.read_text(encoding="utf-8")
    if re.search(r"^color_theme\s*=", text, flags=re.M):
        text = re.sub(r"^color_theme\s*=.*$", 'color_theme = "rice"', text, flags=re.M)
    else:
        text = 'color_theme = "rice"\n' + text
    path.write_text(text, encoding="utf-8")


def firefox_profiles() -> list[Path]:
    roots = [
        HOME / ".config/mozilla/firefox",
        HOME / ".mozilla/firefox",
    ]
    found: list[Path] = []
    seen: set[Path] = set()
    for root in roots:
        ini = root / "profiles.ini"
        if not ini.is_file():
            continue
        current: dict[str, str] = {}
        sections: list[dict[str, str]] = []
        for raw in ini.read_text(encoding="utf-8", errors="replace").splitlines():
            line = raw.strip()
            if not line or line.startswith(("#", ";")):
                continue
            if line.startswith("[") and line.endswith("]"):
                if current:
                    sections.append(current)
                current = {}
                continue
            if "=" in line:
                key, value = line.split("=", 1)
                current[key.strip()] = value.strip()
        if current:
            sections.append(current)
        for section in sections:
            rel = section.get("Path")
            if not rel:
                continue
            path = Path(rel) if section.get("IsRelative", "1") == "0" else root / rel
            if path.is_dir() and path not in seen:
                seen.add(path)
                found.append(path)
    return found


def rgb_list(value: str) -> list[int]:
    return list(hex_to_rgb(value))


def firefox_theme_colors(bg: str, bg2: str, bg3: str, muted: str, accent: str, fg: str, border: str) -> dict[str, str]:
    return {
        "frame": bg,
        "frame_inactive": bg,
        "toolbar": bg,
        "toolbar_text": fg,
        "icons": accent,
        "icons_attention": fg,
        "toolbar_top_separator": bg,
        "toolbar_bottom_separator": bg,
        "toolbar_vertical_separator": bg2,
        "tab_selected": bg2,
        "tab_text": fg,
        "tab_background_text": muted,
        "tab_line": accent,
        "tab_loading": accent,
        "toolbar_field": bg2,
        "toolbar_field_text": fg,
        "toolbar_field_border": border,
        "toolbar_field_focus": bg2,
        "toolbar_field_text_focus": fg,
        "popup": bg2,
        "popup_text": fg,
        "popup_border": border,
        "popup_highlight": bg3,
        "popup_highlight_text": fg,
        "sidebar": bg,
        "sidebar_text": fg,
        "sidebar_border": bg,
        "sidebar_highlight": bg2,
        "sidebar_highlight_text": fg,
        "button_background_hover": bg3,
        "button_background_active": bg2,
        "ntp_background": bg,
        "ntp_text": fg,
        "bookmark_text": fg,
    }


FIREFOX_BACKGROUND = """\
function apply(message) {
  if (message && message.colors) {
    browser.theme.update({ colors: message.colors });
  }
}

async function baked() {
  try {
    const response = await fetch(browser.runtime.getURL("colors.json"));
    apply({ colors: await response.json() });
  } catch (e) {}
}

function connect() {
  let port;
  try {
    port = browser.runtime.connectNative("rice_theme");
  } catch (e) {
    return;
  }
  port.onMessage.addListener(apply);
  port.onDisconnect.addListener(() => setTimeout(connect, 1000));
}

baked();
connect();
"""


def install_firefox_host() -> None:
    host = HOME / ".config/quickshell/scripts/firefox-theme-host.py"
    host.chmod(host.stat().st_mode | 0o111)
    manifest = {
        "name": "rice_theme",
        "description": "Apply the wallpaper palette to Firefox",
        "path": str(host),
        "type": "stdio",
        "allowed_extensions": ["rice-theme@local"],
    }
    payload = json.dumps(manifest, indent=2) + "\n"
    for directory in (
        HOME / ".mozilla/native-messaging-hosts",
        HOME / ".config/mozilla/native-messaging-hosts",
    ):
        try:
            directory.mkdir(parents=True, exist_ok=True)
            (directory / "rice_theme.json").write_text(payload, encoding="utf-8")
        except OSError as exc:
            print(f"apply-app-theme: firefox host {directory}: {exc}", file=sys.stderr)


def install_firefox_theme() -> None:
    """Build a native Firefox color theme and point every Firefox profile at it."""
    c = colors()
    bg, bg2, bg3 = c.get("RICE_BG"), c.get("RICE_BG2"), c.get("RICE_BG3")
    muted, accent, fg, border = (
        c.get("RICE_MUTED"),
        c.get("RICE_ACCENT"),
        c.get("RICE_FG"),
        c.get("RICE_BORDER"),
    )
    if not all((bg, bg2, bg3, muted, accent, fg, border)):
        return

    theme_dir = HOME / ".config/firefox-theme"
    theme_dir.mkdir(parents=True, exist_ok=True)
    addon_id = "rice-theme@local"
    version = "2.0.0"
    theme_colors = firefox_theme_colors(bg, bg2, bg3, muted, accent, fg, border)
    # static themes don't restyle a window that's already open
    manifest = {
        "manifest_version": 3,
        "name": "Rice",
        "version": version,
        "browser_specific_settings": {
            "gecko": {"id": addon_id, "strict_min_version": "128.0"}
        },
        "permissions": ["theme", "nativeMessaging"],
        "background": {"scripts": ["background.js"]},
    }
    xpi_path = theme_dir / f"{addon_id}.xpi"
    import zipfile

    with zipfile.ZipFile(xpi_path, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        zf.writestr("manifest.json", json.dumps(manifest, indent=2))
        zf.writestr("background.js", FIREFOX_BACKGROUND)
        zf.writestr("colors.json", json.dumps(theme_colors))
    install_firefox_host()

    import time
    import uuid

    now_ms = int(time.time() * 1000)
    profiles = firefox_profiles()
    for profile in profiles:
        if not profile.is_dir():
            continue
        ext_dir = profile / "extensions"
        ext_dir.mkdir(parents=True, exist_ok=True)
        dest = ext_dir / f"{addon_id}.xpi"
        dest.write_bytes(xpi_path.read_bytes())

        store = profile / "extensions.json"
        if not store.is_file():
            continue
        try:
            data = json.loads(store.read_text(encoding="utf-8"))
        except json.JSONDecodeError:
            continue
        addons = data.get("addons")
        if not isinstance(addons, list):
            continue
        mode_file = HOME / ".config/rice/color-mode"
        try:
            color_mode = mode_file.read_text(encoding="utf-8").strip().lower()
        except OSError:
            color_mode = "dark"
        fallback = (
            "firefox-compact-light@mozilla.org"
            if color_mode == "light"
            else "firefox-compact-dark@mozilla.org"
        )
        for addon in addons:
            # leave a built-in theme on underneath
            if addon.get("id") == fallback:
                addon["active"] = True
                addon["userDisabled"] = False
            elif addon.get("type") == "theme":
                addon["active"] = False
                addon["userDisabled"] = True
        existing = next((a for a in addons if a.get("id") == addon_id), None)
        uri = f"jar:file://{dest}!/"
        if existing is None:
            addons.append(
                {
                    "id": addon_id,
                    "syncGUID": "{" + str(uuid.uuid4()) + "}",
                    "version": "2.0.0",
                    "type": "extension",
                    "loader": None,
                    "manifestVersion": 3,
                    "defaultLocale": {"name": "Rice"},
                    "visible": True,
                    "active": True,
                    "userDisabled": False,
                    "appDisabled": False,
                    "embedderDisabled": False,
                    "installDate": now_ms,
                    "updateDate": now_ms,
                    "applyBackgroundUpdates": 1,
                    "path": str(dest),
                    "skinnable": False,
                    "softDisabled": False,
                    "foreignInstall": True,
                    "strictCompatibility": False,
                    "locales": [],
                    "targetApplications": [
                        {"id": "toolkit@mozilla.org", "minVersion": "128.0", "maxVersion": "*"}
                    ],
                    "targetPlatforms": [],
                    "seen": True,
                    "dependencies": [],
                    "icons": {},
                    "blocklistState": 0,
                    "hidden": False,
                    "rootURI": uri,
                    "location": "app-profile",
                }
            )
        else:
            existing.update(
                {
                    "active": True,
                    "userDisabled": False,
                    "appDisabled": False,
                    "updateDate": now_ms,
                    "path": str(dest),
                    "rootURI": uri,
                    "version": "2.0.0",
                    "type": "extension",
                }
            )
        store.write_text(json.dumps(data, separators=(",", ":")), encoding="utf-8")


def install_firefox_detach_tab() -> None:
    """Keep the Super+D tab-detach extension in Firefox Developer Edition."""
    src = HOME / ".config/firefox-theme/detach-tab"
    manifest_path = src / "manifest.json"
    background = src / "background.js"
    if not manifest_path.is_file() or not background.is_file():
        return

    addon_id = "detach-tab@local"
    xpi_path = HOME / ".config/firefox-theme" / f"{addon_id}.xpi"
    import zipfile

    with zipfile.ZipFile(xpi_path, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        zf.writestr("manifest.json", manifest_path.read_text(encoding="utf-8"))
        zf.writestr("background.js", background.read_text(encoding="utf-8"))

    profiles = firefox_profiles()
    if not profiles:
        return
    profile = profiles[0]
    ext_dir = profile / "extensions"
    ext_dir.mkdir(parents=True, exist_ok=True)
    dest = ext_dir / f"{addon_id}.xpi"
    dest.write_bytes(xpi_path.read_bytes())

    store = profile / "extensions.json"
    if not store.is_file():
        return
    try:
        data = json.loads(store.read_text(encoding="utf-8"))
    except json.JSONDecodeError:
        return
    addons = data.get("addons")
    if not isinstance(addons, list):
        return

    import time
    import uuid

    now_ms = int(time.time() * 1000)
    uri = f"jar:file://{dest}!/"
    existing = next((a for a in addons if a.get("id") == addon_id), None)
    if existing is None:
        addons.append(
            {
                "id": addon_id,
                "syncGUID": "{" + str(uuid.uuid4()) + "}",
                "version": "1.0.0",
                "type": "extension",
                "loader": None,
                "manifestVersion": 3,
                "defaultLocale": {"name": "Detach tab"},
                "visible": True,
                "active": True,
                "userDisabled": False,
                "appDisabled": False,
                "embedderDisabled": False,
                "installDate": now_ms,
                "updateDate": now_ms,
                "applyBackgroundUpdates": 1,
                "path": str(dest),
                "skinnable": False,
                "softDisabled": False,
                "foreignInstall": True,
                "strictCompatibility": False,
                "locales": [],
                "targetApplications": [
                    {"id": "toolkit@mozilla.org", "minVersion": "128.0", "maxVersion": "*"}
                ],
                "targetPlatforms": [],
                "seen": True,
                "dependencies": [],
                "icons": {},
                "blocklistState": 0,
                "hidden": False,
                "rootURI": uri,
                "location": "app-profile",
                "userPermissions": {"permissions": ["tabs"], "origins": [], "data_collection": []},
            }
        )
    else:
        existing.update(
            {
                "active": True,
                "userDisabled": False,
                "appDisabled": False,
                "updateDate": now_ms,
                "path": str(dest),
                "rootURI": uri,
                "version": "1.0.0",
                "type": "extension",
            }
        )
    store.write_text(json.dumps(data, separators=(",", ":")), encoding="utf-8")


def main() -> None:
    # one app failing shouldn't stop the rest
    for step in (
        merge_vscode,
        merge_fastfetch,
        merge_heroic,
        merge_kde,
        merge_discord,
        merge_bottom,
        patch_hyprlock,
        install_firefox_theme,
        install_firefox_detach_tab,
    ):
        try:
            step()
        except Exception as exc:
            print(f"apply-app-theme: {step.__name__}: {exc}", file=sys.stderr)


if __name__ == "__main__":
    main()
