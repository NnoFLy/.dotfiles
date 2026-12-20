#!/usr/bin/env bash

selection=$(
    cliphist list |
    wmenu \
        -i \
        -l 12 \
        -p "Clipboard:" \
        -f "Maple Mono CN NF 12"
        # -N "1e1e2e" \
        # -n "cdd6f4" \
        # -M "313244" \
        # -m "cdd6f4" \
        # -S "89b4fa" \
        # -s "1e1e2e"
) || exit 0

[ -n "$selection" ] || exit 0

printf '%s\n' "$selection" | cliphist decode | wl-copy
