#!/usr/bin/env python3
"""App launcher query: apps, math, units, currency, and ? web search."""

import json
import math
import re
import shutil
import subprocess
import sys
import time
import urllib.parse
import urllib.request
from pathlib import Path

import gi

gi.require_version("Gio", "2.0")
from gi.repository import Gio

HOME = Path.home()
USAGE = HOME / ".local/state/rice/launcher-usage.json"
RATES = HOME / ".cache/rice/rates.json"
CRYPTO = HOME / ".cache/rice/crypto.json"

ENGINES = [
    ("", "Google", "https://www.google.com/search?q={q}"),
    ("y", "YouTube", "https://www.youtube.com/results?search_query={q}"),
    ("w", "Wikipedia", "https://en.wikipedia.org/w/index.php?search={q}"),
    ("a", "ArchWiki", "https://wiki.archlinux.org/index.php?search={q}"),
    ("gh", "GitHub", "https://github.com/search?q={q}"),
    ("m", "Maps", "https://www.google.com/maps/search/{q}"),
    ("ddg", "DuckDuckGo", "https://duckduckgo.com/?q={q}"),
]

# Spoken names and non-ISO codes. Any other 3-letter code is looked up in the rate table.
CURRENCY = {
    "usd": "USD", "dollar": "USD", "dollars": "USD", "buck": "USD", "bucks": "USD", "$": "USD",
    "eur": "EUR", "euro": "EUR", "euros": "EUR", "€": "EUR",
    "gbp": "GBP", "pound": "GBP", "pounds": "GBP", "sterling": "GBP", "quid": "GBP", "£": "GBP",
    "jpy": "JPY", "yen": "JPY", "¥": "JPY",
    "cny": "CNY", "rmb": "CNY", "yuan": "CNY", "renminbi": "CNY", "kuai": "CNY", "元": "CNY", "￥": "CNY",
    "cad": "CAD", "loonie": "CAD",
    "aud": "AUD", "aussie": "AUD",
    "nzd": "NZD", "kiwi": "NZD",
    "chf": "CHF", "franc": "CHF", "francs": "CHF",
    "inr": "INR", "rupee": "INR", "rupees": "INR",
    "krw": "KRW", "won": "KRW",
    "mxn": "MXN", "peso": "MXN", "pesos": "MXN",
    "brl": "BRL", "real": "BRL", "reais": "BRL",
    "zar": "ZAR", "rand": "ZAR",
    "try": "TRY", "lira": "TRY",
    "rub": "RUB", "ruble": "RUB", "rubles": "RUB", "rouble": "RUB", "roubles": "RUB",
    "pln": "PLN", "zloty": "PLN", "zł": "PLN",
    "czk": "CZK", "koruna": "CZK",
    "huf": "HUF", "forint": "HUF",
    "sek": "SEK", "krona": "SEK", "kronor": "SEK",
    "nok": "NOK", "krone": "NOK",
    "dkk": "DKK", "kroner": "DKK",
    "thb": "THB", "baht": "THB",
    "vnd": "VND", "dong": "VND",
    "idr": "IDR", "rupiah": "IDR",
    "myr": "MYR", "ringgit": "MYR",
    "php": "PHP",
    "sgd": "SGD",
    "hkd": "HKD",
    "twd": "TWD", "ntd": "TWD",
    "aed": "AED", "dirham": "AED", "dirhams": "AED",
    "sar": "SAR", "riyal": "SAR", "riyals": "SAR",
    "ils": "ILS", "shekel": "ILS", "shekels": "ILS",
    "ngn": "NGN", "naira": "NGN",
    "egp": "EGP",
    "btc": "BTC", "bitcoin": "BTC",
    "eth": "ETH", "ethereum": "ETH",
    "sol": "SOL", "doge": "DOGE", "ltc": "LTC", "xrp": "XRP",
}
COINS = {
    "BTC": "bitcoin", "ETH": "ethereum", "SOL": "solana", "DOGE": "dogecoin",
    "LTC": "litecoin", "XRP": "ripple",
}

# name -> (dimension, factor to base, shown)
UNITS = {}


def add_unit(dim, factor, shown, *names):
    for name in names:
        UNITS[name] = (dim, factor, shown)


add_unit("len", 0.001, "mm", "mm", "millimeter", "millimeters")
add_unit("len", 0.01, "cm", "cm", "centimeter", "centimeters")
add_unit("len", 1, "m", "m", "meter", "meters", "metre", "metres")
add_unit("len", 1000, "km", "km", "kilometer", "kilometers", "kilometre", "kilometres")
add_unit("len", 0.0254, "in", "in", "inch", "inches")
add_unit("len", 0.3048, "ft", "ft", "foot", "feet")
add_unit("len", 0.9144, "yd", "yd", "yard", "yards")
add_unit("len", 1609.344, "mi", "mi", "mile", "miles")
add_unit("mass", 0.001, "g", "g", "gram", "grams")
add_unit("mass", 1, "kg", "kg", "kilogram", "kilograms")
add_unit("mass", 0.0283495, "oz", "oz", "ounce", "ounces")
add_unit("mass", 0.453592, "lb", "lb", "lbs")
add_unit("vol", 0.001, "ml", "ml", "milliliter", "milliliters")
add_unit("vol", 1, "l", "l", "liter", "liters", "litre", "litres")
add_unit("vol", 0.236588, "cup", "cup", "cups")
add_unit("vol", 0.0147868, "tbsp", "tbsp", "tablespoon", "tablespoons")
add_unit("vol", 0.00492892, "tsp", "tsp", "teaspoon", "teaspoons")
add_unit("vol", 3.78541, "gal", "gal", "gallon", "gallons")
add_unit("vol", 0.0295735, "fl oz", "floz")
add_unit("temp", 0, "°C", "c", "°c", "celsius")
add_unit("temp", 0, "°F", "f", "°f", "fahrenheit")
add_unit("temp", 0, "K", "k", "kelvin")
add_unit("data", 1, "B", "b", "byte", "bytes")
add_unit("data", 1000, "KB", "kb")
add_unit("data", 1_000_000, "MB", "mb")
add_unit("data", 1_000_000_000, "GB", "gb")
add_unit("data", 1_000_000_000_000, "TB", "tb")
add_unit("data", 1024, "KiB", "kib")
add_unit("data", 1024**2, "MiB", "mib")
add_unit("data", 1024**3, "GiB", "gib")
add_unit("data", 1024**4, "TiB", "tib")
add_unit("time", 1, "s", "s", "sec", "second", "seconds")
add_unit("time", 60, "min", "min", "mins", "minute", "minutes")
add_unit("time", 3600, "h", "h", "hr", "hour", "hours")
add_unit("time", 86400, "d", "d", "day", "days")
add_unit("time", 604800, "wk", "wk", "week", "weeks")
add_unit("speed", 1, "m/s", "m/s", "mps")
add_unit("speed", 1 / 3.6, "km/h", "km/h", "kmh", "kph")
add_unit("speed", 0.44704, "mph", "mph")
PAIRS = {
    "mm": "in", "cm": "in", "m": "ft", "km": "mi", "in": "cm", "ft": "m", "yd": "m", "mi": "km",
    "g": "oz", "kg": "lb", "oz": "g", "lb": "kg",
    "ml": "tsp", "l": "gal", "cup": "ml", "tbsp": "ml", "tsp": "ml", "gal": "l", "fl oz": "ml",
    "°C": "°F", "°F": "°C", "K": "°C",
    "B": "KB", "KB": "MB", "MB": "GB", "GB": "TB", "KiB": "KB", "MiB": "MB", "GiB": "GB", "TiB": "TB",
    "s": "min", "min": "h", "h": "min", "d": "h", "wk": "d",
    "m/s": "km/h", "km/h": "mph", "mph": "km/h",
}
CONNECTORS = {"to", "in", "into"}
FUNCS = {
    "sqrt": math.sqrt, "abs": abs, "log": math.log10, "ln": math.log, "log10": math.log10,
    "sin": math.sin, "cos": math.cos, "tan": math.tan,
    "floor": math.floor, "ceil": math.ceil, "round": round,
}
CONSTS = {"pi": math.pi, "π": math.pi, "e": math.e, "tau": math.tau}


def row(kind, title, subtitle, action, value, icon=""):
    return {
        "kind": kind,
        "title": title,
        "subtitle": subtitle,
        "icon": icon,
        "action": action,
        "value": value,
    }


def usage():
    try:
        return json.loads(USAGE.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return {}


def remember(app_id):
    data = usage()
    data[app_id] = int(data.get(app_id, 0)) + 1
    USAGE.parent.mkdir(parents=True, exist_ok=True)
    USAGE.write_text(json.dumps(data), encoding="utf-8")


def icon_name(icon):
    if icon is None:
        return ""
    names = icon.get_names() if hasattr(icon, "get_names") else None
    if names:
        return names[0]
    return ""


def apps():
    found = []
    counts = usage()
    for app in Gio.AppInfo.get_all():
        if not app.should_show():
            continue
        app_id = app.get_id() or ""
        if not app_id:
            continue
        name = app.get_display_name() or app.get_name() or app_id
        desc = app.get_description() or ""
        found.append(
            {
                "id": app_id,
                "name": name,
                "desc": desc,
                "icon": icon_name(app.get_icon()),
                "uses": int(counts.get(app_id, 0)),
                "hay": f"{name} {desc} {app_id}".lower(),
            }
        )
    return found


def score(app, words):
    name = app["name"].lower()
    if not words:
        return 1
    if not all(word in app["hay"] for word in words):
        return 0
    if name.startswith(words[0]):
        return 100
    if words[0] in name:
        return 70
    return 40


def app_rows(text):
    words = [w for w in text.lower().split() if w]
    ranked = []
    for app in apps():
        value = score(app, words)
        if value:
            ranked.append((value, app["uses"], app["name"].lower(), app))
    ranked.sort(key=lambda item: (-item[0], -item[1], item[2]))
    return [
        row("app", app["name"], app["desc"], "app", app["id"], app["icon"])
        for _, _, _, app in ranked[:40]
    ]


def plain(value, digits):
    if not math.isfinite(value):
        return ""
    if abs(value) >= 1e15 or (value and abs(value) < 1e-9):
        return f"{value:.6g}"
    text = f"{value:.{digits}f}".rstrip("0").rstrip(".")
    return text or "0"


def math_digits(value):
    if value == int(value) and abs(value) < 1e15:
        return 0
    return 6


def grouped(value, digits):
    text = plain(value, digits)
    if "e" in text or "." not in text and not text.lstrip("-").isdigit():
        return text
    sign = "-" if text.startswith("-") else ""
    body = text[1:] if sign else text
    whole, _, frac = body.partition(".")
    whole = f"{int(whole):,}"
    return sign + whole + (("." + frac) if frac else "")


def evaluate(src):
    cleaned = src.replace("×", "*").replace("÷", "/").replace("**", "^")
    toks = re.findall(r"\d*\.?\d+(?:e[+-]?\d+)?|[a-zπ]+|[-+*/^()!%]|\S", cleaned, re.I)
    i = 0

    def peek():
        return toks[i] if i < len(toks) else None

    def eat(token):
        nonlocal i
        if peek() == token:
            i += 1
            return True
        return False

    def expr():
        value = term()
        while True:
            if eat("+"):
                value += term()
            elif eat("-"):
                value -= term()
            else:
                return value

    def term():
        value = unary()
        while True:
            if eat("*"):
                value *= unary()
            elif eat("/"):
                value /= unary()
            elif peek() and re.match(r"^[\d.(a-zπ]", peek(), re.I) and peek() not in FUNCS and peek() not in CONSTS:
                value *= unary()
            elif peek() in FUNCS or peek() in CONSTS:
                value *= unary()
            else:
                return value

    def unary():
        if eat("-"):
            return -unary()
        if eat("+"):
            return unary()
        return power()

    def power():
        value = postfix()
        if eat("^"):
            return math.pow(value, unary())
        return value

    def postfix():
        value = primary()
        if eat("!"):
            n = int(value)
            if value < 0 or value != n or n > 170:
                raise ValueError
            out = 1
            for k in range(2, n + 1):
                out *= k
            value = out
        elif eat("%"):
            value /= 100
        return value

    def primary():
        nonlocal i
        token = peek()
        if token is None:
            raise ValueError
        i += 1
        if re.match(r"^[\d.]", token):
            return float(token)
        if token == "(":
            value = expr()
            eat(")")
            return value
        lower = token.lower()
        if lower in CONSTS:
            return CONSTS[lower]
        if token in CONSTS:
            return CONSTS[token]
        if lower in FUNCS:
            if eat("("):
                arg = expr()
                eat(")")
                return FUNCS[lower](arg)
            return FUNCS[lower](unary())
        raise ValueError

    try:
        value = expr()
    except (ValueError, ZeroDivisionError, OverflowError):
        return None
    if i != len(toks) or not isinstance(value, (int, float)) or not math.isfinite(value):
        return None
    return float(value)


def looks_math(text):
    if not re.search(r"\d", text):
        return False
    if not re.fullmatch(r"[\d\s.+\-*/^()!%a-zπ×÷,]+", text, re.I):
        return False
    return bool(re.search(r"[+\-*/^%!]|sqrt|pi|log|ln|sin|cos|tan|abs", text, re.I))


def tokenize(text):
    swapped = (
        text.lower()
        .replace("$", " usd ")
        .replace("€", " eur ")
        .replace("£", " gbp ")
        .replace("¥", " jpy ")
        .replace("￥", " cny ")
        .replace("元", " cny ")
        .replace("°", " °")
    )
    swapped = re.sub(r"(\d)([a-z/])", r"\1 \2", swapped)
    swapped = re.sub(r"(°)\s*([cfk])", r"°\2", swapped)
    return [part for part in swapped.split() if part]


def measure(word):
    if word in UNITS:
        return {"unit": UNITS[word]}
    code = CURRENCY.get(word)
    if code:
        return {"cur": code}
    if re.fullmatch(r"[a-z]{3}", word):
        return {"cur": word.upper()}
    return None


def temperature(value, src, dst):
    celsius = (value - 32) * 5 / 9 if src == "°F" else value - 273.15 if src == "K" else value
    if dst == "°F":
        return celsius * 9 / 5 + 32
    if dst == "K":
        return celsius + 273.15
    return celsius


def cached(path, max_age):
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return None
    if time.time() - data.get("fetched", 0) > max_age:
        return None
    return data


def save(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data), encoding="utf-8")


def fiat_rates():
    fresh = cached(RATES, 6 * 3600)
    if fresh and fresh.get("rates"):
        return fresh["rates"]
    try:
        request = urllib.request.Request(
            "https://open.er-api.com/v6/latest/USD",
            headers={"User-Agent": "rice-launcher"},
        )
        with urllib.request.urlopen(request, timeout=4) as res:
            payload = json.load(res)
        if payload.get("result") == "success" and payload.get("rates"):
            save(RATES, {"fetched": time.time(), "rates": payload["rates"]})
            return payload["rates"]
    except (OSError, ValueError):
        pass
    stale = cached(RATES, 10**9)
    return (stale or {}).get("rates") or {}


def coin_rates():
    fresh = cached(CRYPTO, 10 * 60)
    if fresh and fresh.get("rates"):
        return fresh["rates"]
    ids = ",".join(COINS.values())
    url = f"https://api.coingecko.com/api/v3/simple/price?vs_currencies=usd&ids={ids}"
    try:
        request = urllib.request.Request(url, headers={"User-Agent": "rice-launcher"})
        with urllib.request.urlopen(request, timeout=4) as res:
            payload = json.load(res)
        rates = {}
        for ticker, name in COINS.items():
            usd = (payload.get(name) or {}).get("usd")
            if usd:
                rates[ticker] = 1 / float(usd)
        if rates:
            save(CRYPTO, {"fetched": time.time(), "rates": rates})
            return rates
    except (OSError, ValueError, TypeError):
        pass
    stale = cached(CRYPTO, 10**9)
    return (stale or {}).get("rates") or {}


def money(amount, src, dst):
    rates = dict(fiat_rates())
    if src in COINS or dst in COINS:
        rates.update(coin_rates())
    # A code counts when the rate table has it, so every listed currency works.
    if src not in rates or dst not in rates:
        if src not in rates and dst not in rates:
            return None
        return row("answer", "Exchange rates unavailable", f"{grouped(amount, 2)} {src}", "copy", "")
    value = amount / rates[src] * rates[dst]
    one = 1 / rates[src] * rates[dst]
    return row(
        "answer",
        f"{grouped(value, 2)} {dst}",
        f"{grouped(amount, 2)} {src} · 1 {src} = {grouped(one, 4)} {dst}",
        "copy",
        plain(value, 6),
    )


def unit_value(amount, src, dst):
    dim, factor, shown = src
    tdim, tfactor, tshown = dst
    if dim != tdim:
        return None
    if dim == "temp":
        value = temperature(amount, shown, tshown)
    else:
        value = amount * factor / tfactor
    digits = 2 if abs(value) >= 1 else 4
    return row(
        "answer",
        f"{grouped(value, digits)} {tshown}",
        f"{grouped(amount, 4)} {shown}",
        "copy",
        plain(value, digits),
    )


def convert(text):
    words = tokenize(text)
    if len(words) < 2:
        return None
    found = []
    linked = False
    to_target = False
    while len(words) > 1:
        word = words[-1]
        if len(found) == 1 and not linked and word in CONNECTORS:
            linked = True
            to_target = word == "to"
            words.pop()
            continue
        if word in {"k", "m"} and found and "cur" in found[0]:
            break
        item = measure(word)
        if item and found and (("cur" in item) != ("cur" in found[0])):
            break
        if item:
            found.insert(0, item)
        elif word not in CONNECTORS or not found:
            break
        words.pop()
    expr = " ".join(words)
    if not found or len(found) > 2 or not re.search(r"\d", expr):
        return None
    # "5k usd" is five thousand dollars. "5 km" never gets here as a bare k.
    if "cur" in found[0]:
        expr = re.sub(r"(\d)\s*k$", r"\1*1000", expr)
        expr = re.sub(r"(\d)\s*m$", r"\1*1000000", expr)
    amount = evaluate(expr) if re.search(r"[+\-*/^]", expr) else None
    if amount is None:
        try:
            amount = float(expr)
        except ValueError:
            return None
    if "cur" in found[0]:
        src = found[0]["cur"]
        # Any currency lands in USD. "to" is what picks a different currency.
        dst = found[1]["cur"] if to_target and len(found) > 1 else "USD"
        return money(amount, src, dst)
    src = found[0]["unit"]
    if len(found) > 1:
        dst = found[1]["unit"]
    else:
        pair = PAIRS.get(src[2])
        dst = next((unit for unit in UNITS.values() if unit[2] == pair), None)
    if not dst:
        return None
    return unit_value(amount, src, dst)


def math_row(text, forced=False):
    body = text.strip()
    if body.startswith("="):
        forced = True
        body = body[1:].strip()
    if not body or (not forced and not looks_math(body)):
        return None
    value = evaluate(body)
    if value is None:
        return None
    digits = math_digits(value)
    return row("answer", grouped(value, digits), body, "copy", plain(value, digits))


def web_rows(text):
    raw = text.strip()
    bang = ""
    query = raw
    match = re.match(r"^(\S+)\s+(.*)$", raw)
    if match and any(engine[0] == match.group(1).lower() for engine in ENGINES if engine[0]):
        bang = match.group(1).lower()
        query = match.group(2).strip()
    if not query:
        return [row("web", name, f"?{code}" if code else "Default", "browse", "", "") for code, name, _url in ENGINES]
    encoded = urllib.parse.quote(query)
    ordered = list(ENGINES)
    if bang:
        ordered.sort(key=lambda engine: engine[0] != bang)
    rows = []
    for code, name, url in ordered:
        if bang and code != bang and code:
            continue
        if not bang or code == bang:
            rows.append(row("web", f"{name}: {query}", f"?{code}" if code else "Search", "browse", url.format(q=encoded)))
        if bang:
            break
    if bang:
        return rows
    return [
        row("web", f"{name}: {query}", f"?{code}" if code else "Search", "browse", url.format(q=encoded))
        for code, name, url in ENGINES
    ]


def run_rows(text):
    cmd = text.strip()
    if not cmd:
        return [row("run", "Type a command", "Enter runs it · Ctrl Enter opens it in kitty", "run", "")]
    return [row("run", cmd, "Run · Ctrl Enter opens it in kitty", "run", cmd)]


def query(text):
    raw = text or ""
    stripped = raw.strip()
    if stripped.startswith("?"):
        return {"rows": web_rows(stripped[1:])}
    if stripped.startswith(">"):
        return {"rows": run_rows(stripped[1:])}
    answer = None
    if not stripped.startswith("="):
        answer = convert(stripped)
    if answer is None:
        answer = math_row(stripped)
    rows = app_rows("" if stripped.startswith("=") else stripped)
    if answer:
        rows.insert(0, answer)
    return {"rows": rows}


def open_app(app_id):
    remember(app_id)
    binary = "gtk4-launch" if shutil.which("gtk4-launch") else "gtk-launch"
    subprocess.Popen([binary, app_id], start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def copy_text(text):
    if shutil.which("wl-copy"):
        subprocess.run(["wl-copy", "--", text], check=False)


def browse(url):
    if url:
        subprocess.Popen(["xdg-open", url], start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def run_cmd(cmd, terminal):
    if not cmd:
        return
    if terminal and shutil.which("kitty"):
        subprocess.Popen(["kitty", "--hold", "sh", "-c", cmd], start_new_session=True)
    else:
        subprocess.Popen(["sh", "-c", cmd], start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else "query"
    arg = sys.argv[2] if len(sys.argv) > 2 else ""
    if cmd == "query":
        print(json.dumps(query(arg)))
    elif cmd == "open":
        open_app(arg)
    elif cmd == "copy":
        copy_text(arg)
    elif cmd == "browse":
        browse(arg)
    elif cmd == "run":
        run_cmd(arg, "--terminal" in sys.argv[3:])
    else:
        raise SystemExit("usage: launcher.py query|open|copy|browse|run")


if __name__ == "__main__":
    main()
