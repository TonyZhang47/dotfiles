#!/usr/bin/env bash
# super+i. open the task manager, press again to close.
class=htop-tasks
addr=$(hyprctl clients -j | python3 -c '
import json, sys
class_name = sys.argv[1]
try:
    clients = json.load(sys.stdin)
except json.JSONDecodeError:
    clients = []
for client in clients:
    if client.get("class") == class_name or client.get("initialClass") == class_name:
        print(client.get("address", ""))
        break
' "$class")

if [ -n "$addr" ]; then
    hyprctl dispatch "hl.dsp.window.close({ window = \"address:$addr\" })"
    exit 0
fi

exec kitty --class "$class" --title Tasks \
    --override remember_window_size=no \
    --override cursor_trail=0 \
    --override cursor_blink_interval=0 \
    htop
