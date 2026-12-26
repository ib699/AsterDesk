#!/bin/sh

if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
    exec python3 "$(dirname -- "$(readlink -f -- "$0")")/hypr_displays.py" "$@"
fi

exec python3 "$(dirname -- "$(readlink -f -- "$0")")/display_layout.py" "$@"
