#!/bin/sh
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd -P)
case "${1:-}" in
    keyboard) exec "$root/scripts/hardware/keyboard-layouts.sh" next ;;
    settings) exec "$root/settings/run.sh" ;;
    battery)
        for supply in /sys/class/power_supply/*; do
            [ -r "$supply/type" ] && read -r type < "$supply/type" && [ "$type" = Battery ] || continue
            if [ -r "$supply/scope" ] && read -r scope < "$supply/scope" && [ "$scope" = Device ]; then continue; fi
            [ -r "$supply/capacity" ] && read -r charge < "$supply/capacity" || continue
            case "$charge" in ''|*[!0-9]*) continue ;; esac
            charging=0
            if [ -r "$supply/status" ] && read -r state < "$supply/status" && [ "$state" = Charging ]; then charging=1; fi
            printf '%s %s\n' "$charge" "$charging"
            break
        done ;;
    usb|sound|night-light) exec "$root/settings/run.sh" "--$1" ;;
    lock|suspend|hibernate|reboot|poweroff) exec "$root/scripts/session/panel-menu.sh" "$1" ;;
    *) exit 2 ;;
esac
