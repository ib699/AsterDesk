#!/usr/bin/env bash
# Own the Hyprland session services and update them when desktop settings change.
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
source "$root/scripts/lib/runtime.sh"

export ASTERDESK_DIR="$root"
export ASTERDESK_HYPR_RUNTIME="${XDG_RUNTIME_DIR:?}/hypr/${HYPRLAND_INSTANCE_SIGNATURE:?}"
export ASTERDESK_HOST="${HOSTNAME:-$(</proc/sys/kernel/hostname)}"
export ASTERDESK_OS="$( ( . /etc/os-release; printf '%s' "${NAME:-Linux}" ) 2>/dev/null || printf Linux)"
runtime=$ASTERDESK_HYPR_RUNTIME
background_pid= idle_pid= shell_pid=
last_palette= last_wallpaper= last_idle=

cleanup() {
    local pid
    for pid in "$shell_pid" "$background_pid" "$idle_pid"; do
        if [[ -n $pid ]]; then kill "$pid" 2>/dev/null || :; fi
    done
    wait 2>/dev/null || :
}
trap cleanup EXIT
trap 'exit 0' INT TERM HUP

update_palette() {
    local name value separator='' key
    local -A colors=()
    while IFS='=' read -r name value; do
        if [[ $name =~ ^[a-zA-Z0-9_]+$ && $value =~ ^#[a-fA-F0-9]{6}$ ]]; then
            colors[$name]=$value
        fi
    done < "$root/themes/bar/$palette"
    local bg=${colors[black]:-#25282d} fg=${colors[white]:-#e6edf3}
    local accent=${colors[accent]:-${colors[blue]:-#91aec9}}
    local selection=${colors[grey]:-#353c4b} muted=${colors[muted]:-#b8c2ce}
    colors[accent]=$accent
    {
        printf '{'
        for key in "${!colors[@]}"; do
            printf '%s"%s":"%s"' "$separator" "$key" "${colors[$key]}"
            separator=,
        done
        printf '}\n'
    } | atomic_write "$runtime/asterdesk-palette.json"
    {
        cat "$root/hyprland/fuzzel.ini"
        printf '\n[colors]\n'
        printf 'background=%sff\ntext=%sff\nprompt=%sff\ninput=%sff\nmatch=%sff\n' "${bg#\#}" "${fg#\#}" "${accent#\#}" "${fg#\#}" "${accent#\#}"
        printf 'selection=%sff\nselection-text=%sff\nselection-match=%sff\ncounter=%sff\nborder=%sff\n' "${selection#\#}" "${fg#\#}" "${accent#\#}" "${muted#\#}" "${selection#\#}"
    } | atomic_write "$runtime/asterdesk-fuzzel.ini"
}

update_idle() {
    local seconds=$1 lock
    # Hypridle invokes commands via a shell.
    printf -v lock '%q' "$root/hyprland/action.sh"
    {
        printf 'general {\n  lock_cmd = %s lock\n  before_sleep_cmd = loginctl lock-session\n  inhibit_sleep = 3\n}\n' "$lock"
        if ((seconds)); then
            printf "listener {\n  timeout = %d\n  on-timeout = hyprctl dispatch 'hl.dsp.dpms({action=\"off\"})'\n  on-resume = hyprctl dispatch 'hl.dsp.dpms({action=\"on\"})'\n}\n" "$seconds"
        fi
    } | atomic_write "$runtime/asterdesk-hypridle.conf"
    if [[ -n $idle_pid ]]; then kill "$idle_pid" 2>/dev/null || :; wait "$idle_pid" 2>/dev/null || :; fi
    hypridle -c "$runtime/asterdesk-hypridle.conf" 9>&- &
    idle_pid=$!
}

refresh() {
    local palette=tundra wallpaper='' seconds next_pid
    if [[ -r $state_dir/theme ]]; then
        { IFS= read -r palette || :; IFS= read -r wallpaper || :; } < "$state_dir/theme"
    fi
    if [[ ! $palette =~ ^[a-z0-9_-]+$ || ! -f $root/themes/bar/$palette ]]; then palette=tundra; fi
    if [[ ! -f $wallpaper ]]; then wallpaper="$root/assets/wallpapers/asterdesk.png"; fi
    if [[ $palette != "$last_palette" ]]; then
        update_palette
        last_palette=$palette
    fi
    if [[ $wallpaper != "$last_wallpaper" ]]; then
        swaybg -i "$wallpaper" -m fill 9>&- &
        next_pid=$!
        if [[ -n $background_pid ]]; then kill "$background_pid" 2>/dev/null || :; wait "$background_pid" 2>/dev/null || :; fi
        background_pid=$next_pid
        last_wallpaper=$wallpaper
    fi
    seconds=$(read_idle_timeout 2>/dev/null || printf 600)
    if [[ $seconds != "$last_idle" ]]; then
        update_idle "$seconds"
        last_idle=$seconds
    fi
}

# One supervisor per compositor, including during repeated startup requests.
exec 9>"$runtime/asterdesk-session.lock"
flock -n 9 || exit 0
refresh
if systemctl --user is-active --quiet mako.service; then
    systemctl --user stop mako.service || :
fi
quickshell --no-duplicate --path "$root/hyprland/quickshell" 9>&- &
shell_pid=$!

# Settings writes atomically. Poll the two small state files without an extra watcher dependency.
while kill -0 "$shell_pid" 2>/dev/null; do
    sleep 1
    refresh
done
wait "$shell_pid"
