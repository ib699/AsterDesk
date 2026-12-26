#!/bin/sh
set -eu
KESTRELDESK_DIR=$(CDPATH= cd -- "$(dirname -- "$(readlink -f -- "$0")")/../.." && pwd)

if [ "${XDG_SESSION_TYPE:-}" = x11 ] ||
   { [ -z "${XDG_SESSION_TYPE:-}" ] && [ -n "${DISPLAY:-}" ] && [ -z "${WAYLAND_DISPLAY:-}" ]; }; then
    printf '%s\n' 'This terminal is inside X11. Press Ctrl+Alt+F3, sign in at the text console, and run this command there.' >&2
    exit 1
fi

# LightDM may spawn the session command before switching to its virtual terminal.
case ${XDG_SEAT:-seat0}:${XDG_VTNR:-} in
    seat0:[1-9]|seat0:[1-9][0-9])
        if [ -r /sys/class/tty/tty0/active ]; then
            attempts=0
            while read -r active_vt </sys/class/tty/tty0/active && [ "$active_vt" != "tty$XDG_VTNR" ]; do
                if [ "$attempts" -ge 30 ]; then
                    printf 'Hyprland is waiting for tty%s. Switch to that console and launch it again.\n' "$XDG_VTNR" >&2
                    exit 1
                fi
                sleep 0.1
                attempts=$((attempts + 1))
            done
        fi ;;
esac

export KESTRELDESK_DIR
export XDG_CURRENT_DESKTOP=Hyprland XDG_SESSION_DESKTOP=Hyprland XDG_SESSION_TYPE=wayland
export PATH="$HOME/.local/bin:$PATH"

exec start-hyprland -- --config "$KESTRELDESK_DIR/config/hyprland/hyprland.lua"
