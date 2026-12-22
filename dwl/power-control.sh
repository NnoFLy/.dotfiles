#!/usr/bin/env bash

set -euo pipefail

get_profile() {
    tlpctl get | tr -d '[:space:]'
}

if [[ "${1:-}" == "cycle" ]]; then
    current="$(get_profile)"

    case "$current" in
        power-saver) next="balanced" ;;
        balanced)    next="performance" ;;
        performance) next="power-saver" ;;
        *) exit 1 ;;
    esac

    # Apply the new profile
    if ! tlpctl set "$next"; then
        notify-send "Power Profile" "Failed to change profile"
        exit 1
    fi

    # Wait until TLP reports the new profile
    for _ in {1..20}; do
        [[ "$(get_profile)" == "$next" ]] && break
        sleep 0.1
    done

    # Notification uses NEXT, never the old CURRENT value
    case "$next" in
        performance)
            icon=""
            label="Performance"
            message="Maximum performance enabled"
            ;;
        balanced)
            icon=""
            label="Balanced"
            message="Balanced power profile enabled"
            ;;
        power-saver)
            icon=""
            label="Power Saver"
            message="Battery saving enabled"
            ;;
    esac

    notify-send -a "Power Profile" "$icon $label Mode" "$message"

    # Refresh Waybar after TLP confirms the change
    pkill -RTMIN+8 -x waybar || true

    exit 0
fi

if ! current="$(get_profile 2>/dev/null)"; then
    printf '{"text":"?","tooltip":"TLP unavailable"}\n'
    exit 0
fi

case "$current" in
    performance)
        icon=""
        label="Performance"
        class="performance"
        ;;
    balanced)
        icon=""
        label="Balanced"
        class="balanced"
        ;;
    power-saver)
        icon=""
        label="Power Saver"
        class="power-saver"
        ;;
    *)
        icon="?"
        label="Unknown"
        class="unknown"
        ;;
esac

printf '{"text":"%s","tooltip":"Power profile: %s","class":"%s"}\n' \
    "$icon" "$label" "$class"
