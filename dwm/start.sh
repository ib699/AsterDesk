#!/bin/sh

project_dir=$(CDPATH= cd -- "$(dirname -- "$(readlink -f -- "$0")")/.." && pwd) || exit 1
export ASTERDESK_DIR="$project_dir"
export PATH="$HOME/.local/bin:$PATH"

if ! command -v asterdesk >/dev/null; then
    printf 'AsterDesk is missing from PATH. Build and install it from %s/dwm.\n' "$project_dir" >&2
    exit 1
fi

# Keep the root window dark while XRandR configures the displays.
xsetroot -solid '#25282d'
"$project_dir/scripts/hardware/displays.sh"
"$project_dir/scripts/appearance/theme-menu.sh" --restore

# D-Bus-activated GTK apps need the display from this X11 session.
if command -v dbus-update-activation-environment >/dev/null; then
    dbus-update-activation-environment --systemd DISPLAY XAUTHORITY ASTERDESK_DIR
fi

[ ! -r "$HOME/.Xresources" ] || xrdb merge "$HOME/.Xresources"
if command -v xbacklight >/dev/null; then
    xbacklight -set 10 &
fi
xset r rate 200 50 &

"$project_dir/scripts/hardware/restore-x11.sh" || :
"$project_dir/scripts/hardware/keyboard-layouts.sh" restore || :

if command -v xcompmgr >/dev/null; then
    xcompmgr -c -C -t -5 -l -5 -r 8 -o 0.50 &
fi

if [ -f "${XDG_STATE_HOME:-$HOME/.local/state}/AsterDesk/usb-automount" ] &&
   command -v udiskie >/dev/null; then
    udiskie --automount --no-tray --no-notify &
    automounter=$!
fi

"$project_dir/dwm/scripts/bar.sh" &
native_status=$!
trap 'for job in "$native_status" ${shell_pid:+"$shell_pid"} ${automounter:+"$automounter"}; do
    kill "$job" 2>/dev/null || :
done' 0

if [ "${ASTERDESK_NATIVE_BAR:-0}" != 1 ] && command -v quickshell >/dev/null; then
    ASTERDESK_DWM_SHELL=1 QT_QPA_PLATFORM=xcb QT_ENABLE_HIGHDPI_SCALING=0 QS_NO_RELOAD_POPUP=1 \
        quickshell --no-duplicate --path "$project_dir/hyprland/quickshell" &
    shell_pid=$!
fi

while asterdesk; do
    :
done
