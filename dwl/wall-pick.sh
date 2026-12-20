#!/usr/bin/env bash

set -euo pipefail

WALLPAPER_DIR="$HOME/.dotfiles/walls/"
LINK="$HOME/current-wallpaper"
MODE="fill"

mkdir -p "$(dirname "$LINK")"

# Collect supported image files, newest first.
mapfile -d '' -t images < <(
    find "$WALLPAPER_DIR" -type f \
        \( -iname '*.jpg' \
        -o -iname '*.jpeg' \
        -o -iname '*.png' \
        -o -iname '*.webp' \
        -o -iname '*.avif' \) \
        -printf '%T@ %p\0' |
        sort -z -nr |
        while IFS= read -r -d '' entry; do
            printf '%s\0' "${entry#* }"
        done
)

if ((${#images[@]} == 0)); then
    notify-send "Wallpaper picker" "No wallpapers found."
    exit 1
fi

# Select with live image preview.
selected=$(
    printf '%s\n' "${images[@]}" |
    fzf \
        --prompt="Wallpaper > " \
        --delimiter='/' \
        --with-nth=-1 \
        --height=100% \
        --layout=reverse \
        --border=rounded \
        --preview='chafa --size 100x50 --animate off {}' \
        --preview-window='right:75%:wrap'
) || exit 0

[[ -f "$selected" ]] || exit 1

selected="$(realpath -e -- "$selected")"

# Create a temporary symlink.
tmp="${LINK}.tmp.$$"
trap 'rm -f -- "$tmp"' EXIT

ln -s -- "$selected" "$tmp"
mv -Tf -- "$tmp" "$LINK"

# Replace the current wallpaper process.
pkill -x swaybg 2>/dev/null || true

nohup swaybg \
    -i "$LINK" \
    -m "$MODE" \
    >/dev/null 2>&1 </dev/null &

notify-send "Wallpaper changed" "$(basename "$selected")"
