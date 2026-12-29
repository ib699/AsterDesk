#!/usr/bin/env bash
set -euo pipefail

case "${1:-}" in
    status)
        if command -v brightnessctl >/dev/null &&
           reading=$(brightnessctl -c backlight -m 2>/dev/null) &&
           IFS=, read -r _ _ _ percent _ <<<"$reading" &&
           [[ $percent =~ ^([0-9]{1,3})%$ ]]; then
            printf '%s\n' "${BASH_REMATCH[1]}"
        else
            printf '%s\n' -1
        fi
        ;;
    set)
        [[ ${2:-} =~ ^[0-9]{1,3}$ ]] && ((10#$2 >= 1 && 10#$2 <= 100)) || exit 2
        exec brightnessctl -q -c backlight set "$2%"
        ;;
    *) exit 2 ;;
esac
