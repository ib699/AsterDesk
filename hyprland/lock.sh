#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
source "$root/scripts/lib/runtime.sh"

fail() {
    printf '%s\n' "$1" >&2
    if command -v notify-send >/dev/null; then notify-send "Lock screen" "$1" || :; fi
    exit 1
}

command -v hyprlock >/dev/null || fail 'Install Hyprlock to lock the Hyprland session.'
[[ -n ${XDG_RUNTIME_DIR:-} && -n ${HYPRLAND_INSTANCE_SIGNATURE:-} && -n ${WAYLAND_DISPLAY:-} ]] ||
    fail 'Open the lock screen from an active Hyprland session.'

runtime="$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE"
exec 9>"$runtime/asterdesk-screen-lock"
flock -n 9 || exit 0

palette=tundra wallpaper=''
if [[ -r $state_dir/theme ]]; then
    { IFS= read -r palette || :; IFS= read -r wallpaper || :; } <"$state_dir/theme"
fi
[[ $palette =~ ^[a-z0-9_-]+$ && -r $root/themes/bar/$palette ]] || palette=tundra
[[ -f $wallpaper && -r $wallpaper ]] || wallpaper="$root/assets/wallpapers/asterdesk.png"
wallpaper=$(realpath -e -- "$wallpaper")

# Use a predictable configuration path even when the selected filename contains punctuation.
work=$(mktemp -d -- "$runtime/asterdesk-hyprlock.XXXXXX")
extension=${wallpaper##*.}
[[ $extension =~ ^[A-Za-z0-9]+$ ]] || extension=png
export ASTERDESK_LOCK_WALLPAPER="$work/wallpaper.$extension"
trap 'rm -f -- "$ASTERDESK_LOCK_WALLPAPER"; rmdir -- "$work"' EXIT
ln -s -- "$wallpaper" "$ASTERDESK_LOCK_WALLPAPER"

accent=$(awk -F= '
    $1 == "accent" && $2 ~ /^#[[:xdigit:]]{6}$/ { accent = substr($2, 2) }
    $1 == "blue" && $2 ~ /^#[[:xdigit:]]{6}$/ { blue = substr($2, 2) }
    END { print (accent != "" ? accent : blue) }
' "$root/themes/bar/$palette")
export ASTERDESK_LOCK_ACCENT="${accent:-91aec9}"

if ! hyprlock --config "$root/hyprland/hyprlock.conf" 9>&-; then
    display=$WAYLAND_DISPLAY
    [[ $display == /* ]] || display="$XDG_RUNTIME_DIR/$display"
    [[ -S $display ]] || exit 0
    fail 'Hyprlock could not open the lock screen.'
fi
