#!/bin/sh
# Specs only. This is the window's program, so fish never starts and the
# shell banner stays out. The cursor is hidden, keystrokes are discarded,
# and the view is moved to the first line once the window has its size.
fastfetch --config "$HOME/.config/fastfetch/specs.jsonc"
printf '\033[?25l'
sleep 0.2
if [ -n "$KITTY_LISTEN_ON" ]; then
    kitten @ --to "$KITTY_LISTEN_ON" scroll-window start >/dev/null 2>&1
fi
stty -echo -icanon min 1 time 0
while true; do
    dd bs=1 count=1 of=/dev/null status=none 2>/dev/null || sleep 1
done
