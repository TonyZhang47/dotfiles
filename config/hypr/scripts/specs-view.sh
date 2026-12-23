#!/bin/sh
# no fish, so the banner stays out. hide the cursor and eat keys.
# two columns so the normal kitty font still fits every line.
python3 - <<'PY'
import re
import subprocess
from pathlib import Path

CSI = re.compile(r"\x1b\[([0-9;?]*)([A-Za-z])")
KEY_WIDTH = 20


def vis_len(text: str) -> int:
    return len(CSI.sub("", text))


def expand_cha(line: str) -> str:
    out = []
    col = 0
    i = 0
    while i < len(line):
        if line[i] == "\x1b":
            match = CSI.match(line, i)
            if match:
                params, cmd = match.group(1), match.group(2)
                if cmd == "G":
                    target = int(params or "1")
                    need = max(0, target - 1 - col)
                    out.append(" " * need)
                    col += need
                else:
                    out.append(match.group(0))
                i = match.end()
                continue
        out.append(line[i])
        col += 1
        i += 1
    return "".join(out)


raw = subprocess.check_output(
    [
        "fastfetch",
        "--config",
        str(Path.home() / ".config/fastfetch/specs.jsonc"),
        "--pipe",
        "false",
    ],
    text=True,
    errors="replace",
)
lines = [expand_cha(line) for line in raw.splitlines()]
if not lines:
    raise SystemExit(0)

# Keep processors on the left and memory through network on the right.
split_at = next((i for i, line in enumerate(lines) if CSI.sub("", line).startswith("Memory")), None)
if split_at is None:
    split_at = (len(lines) + 1) // 2
left = lines[:split_at]
right = lines[split_at:]
rows = max(len(left), len(right))
width = max((vis_len(line) for line in left), default=KEY_WIDTH)
gap = "   "

for i in range(rows):
    left_line = left[i] if i < len(left) else ""
    right_line = right[i] if i < len(right) else ""
    pad = width - vis_len(left_line)
    print(f"{left_line}{' ' * pad}{gap}{right_line}")
PY
printf '\033[?25l'
sleep 0.2
if [ -n "$KITTY_LISTEN_ON" ]; then
    kitten @ --to "$KITTY_LISTEN_ON" scroll-window start >/dev/null 2>&1
fi
stty -echo -icanon min 1 time 0
while true; do
    dd bs=1 count=1 of=/dev/null status=none 2>/dev/null || sleep 1
done
