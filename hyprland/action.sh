#!/bin/sh
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$(readlink -f -- "$0")")/.." && pwd)
self="$root/hyprland/action.sh"
panel="$root/scripts/session/panel-menu.sh"
case "${1:-}" in
    startup)
        dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP HYPRLAND_INSTANCE_SIGNATURE ASTERDESK_DIR || :
        "$root/scripts/hardware/displays.sh" --hotplug || :
        if [ -f "${XDG_STATE_HOME:-$HOME/.local/state}/AsterDesk/usb-automount" ] &&
           command -v udiskie >/dev/null; then
            udiskie --automount --no-tray --no-notify &
        fi
        exec "$root/hyprland/session.sh" ;;
    quick) exec quickshell ipc --path "$root/hyprland/quickshell" call desktop quick "${2:-}" "${3:-}" ;;
    bar) exec quickshell ipc --path "$root/hyprland/quickshell" call desktop bar ;;
    launcher)
        runtime="${XDG_RUNTIME_DIR:?}/hypr/${HYPRLAND_INSTANCE_SIGNATURE:?}"
        config="$runtime/asterdesk-fuzzel.ini"
        [ -r "$config" ] || config="$root/hyprland/fuzzel.ini"
        shift
        exec fuzzel --config="$config" "$@" ;;
    settings) exec "$root/settings/run.sh" ;;
    appearance|connections|usb) exec "$root/settings/run.sh" "--$1" ;;
    displays) exec "$root/scripts/hardware/displays.sh" --hotplug ;;
    mount|unmount) exec alacritty --hold -e "$root/scripts/hardware/usb-media.sh" "$1" ;;
    screenshot)
        region=$(slurp) || exit 0
        grim -g "$region" - | wl-copy --type image/png ;;
    keyboard) exec hyprctl switchxkblayout all next ;;
    lock) exec hyprlock --config "$root/hyprland/hyprlock.conf" ;;
    reboot|poweroff) exec "$panel" "$1" ;;
    hibernate|suspend)
        if ! pgrep -u "$(id -u)" -x hypridle >/dev/null; then
            exec "$self" lock
        fi
        exec "$panel" "$1-after-lock" ;;
    *) exit 2 ;;
esac
