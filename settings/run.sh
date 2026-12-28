#!/bin/sh
set -eu
settings=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)
if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
    export GDK_BACKEND=wayland
elif [ -n "${DISPLAY:-}" ]; then
    export GDK_BACKEND=x11
fi
exec python3 "$settings/asterdesk-settings.py" "$@"
