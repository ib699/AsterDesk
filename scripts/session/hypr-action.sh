#!/bin/sh
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$(readlink -f -- "$0")")/../.." && pwd)
self="$root/scripts/session/hypr-action.sh"
panel="$root/scripts/session/panel-menu.sh"
case "${1:-}" in
    startup)
        dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP HYPRLAND_INSTANCE_SIGNATURE KESTRELDESK_DIR || :
        "$root/scripts/appearance/theme-menu.sh" --restore || :
        "$root/scripts/hardware/displays.sh" --hotplug || :
        "$root/scripts/hardware/power_settings.py" --restore || :
        if [ -f "${XDG_STATE_HOME:-$HOME/.local/state}/KestrelDesk/usb-automount" ] &&
           command -v udiskie >/dev/null; then
            udiskie --automount --no-tray --no-notify &
        fi
        exec python3 "$root/scripts/session/hypr-panel.py" ;;
    quick|bar) exec python3 "$root/scripts/session/hypr-panel.py" "$@" ;;
    settings) exec "$root/settings/kestreldesk-settings.py" ;;
    appearance) exec "$root/settings/kestreldesk-settings.py" --appearance ;;
    displays) exec "$root/scripts/hardware/displays.sh" --hotplug ;;
    mount|unmount) exec alacritty --hold -e "$root/scripts/hardware/usb-media.py" "$1" ;;
    screenshot)
        region=$(slurp) || exit 0
        grim -g "$region" - | wl-copy --type image/png ;;
    keyboard) exec hyprctl switchxkblayout all next ;;
    lock) exec hyprlock --config "$root/config/hyprland/hyprlock.conf" ;;
    hibernate|suspend)
        if ! pgrep -u "$(id -u)" -x hypridle >/dev/null; then
            exec "$self" lock
        fi
        exec "$panel" "$1-after-lock" ;;
    next|prev)
        exec python3 -c 'import json,subprocess,sys
current = json.loads(subprocess.check_output(["hyprctl","-j","activeworkspace"]))["id"]
target = (current - 1 + (1 if sys.argv[1] == "next" else -1)) % 6 + 1
subprocess.run(["hyprctl","dispatch",f"hl.dsp.focus({{workspace={json.dumps(str(target))}}})"],check=True)' "$1" ;;
    *) exit 2 ;;
esac
