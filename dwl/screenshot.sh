#!/usr/bin/env bash

DIR="$HOME/Pictures/Screenshots"

mkdir -p "$DIR"

FILE="$DIR/screenshot-$(date +%Y%m%d-%H%M%S).png"

grim -g "$(slurp)" "$FILE" && \
  satty -f "$FILE" \
    --output-filename "$DIR/satty-%Y%m%d-%H%M%S.png" \
    --initial-tool arrow \
    --copy-command wl-copy \
    --save-after-copy \
    --early-exit
