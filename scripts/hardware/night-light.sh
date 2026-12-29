#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)
source "$root/scripts/lib/runtime.sh"
preferences="$state_dir/night-light"

case "${1:-}" in
    sync|set|toggle)
        if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} && -n ${XDG_RUNTIME_DIR:-} ]]; then
            exec 9>"$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/asterdesk-night-light.lock"
            flock 9
        fi
        ;;
esac

fail() { printf '%s\n' "$*" >&2; exit 1; }
valid() {
    [[ $1 == off || $1 == on || $1 == schedule ]] &&
        [[ $2 =~ ^[0-9]{1,3}$ ]] && ((10#$2 >= 1 && 10#$2 <= 100)) &&
        [[ $3 =~ ^([01][0-9]|2[0-3]):[0-5][0-9]$ && $4 =~ ^([01][0-9]|2[0-3]):[0-5][0-9]$ && $3 != "$4" ]]
}

mode=off warmth=45 start=20:00 end=07:00
if [[ -r $preferences ]] &&
   read -r saved_mode saved_warmth saved_start saved_end <"$preferences" &&
   valid "$saved_mode" "$saved_warmth" "$saved_start" "$saved_end"; then
    mode=$saved_mode warmth=$((10#$saved_warmth)) start=$saved_start end=$saved_end
fi

active() {
    case "$mode" in
        on) return 0 ;;
        off) return 1 ;;
    esac
    local now
    now=$(date +%H:%M)
    if [[ $start < $end ]]; then
        [[ ( $now > $start || $now == "$start" ) && $now < $end ]]
    else
        [[ $now > $start || $now == "$start" || $now < $end ]]
    fi
}

available() { [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} && -n ${XDG_RUNTIME_DIR:-} ]]; }

apply() {
    available || fail 'Night Light is available in the AsterDesk Hyprland session.'
    local prefix="$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/asterdesk-night-light"
    local current target='' reply green blue
    current=$(hyprctl -j getoption decoration:screen_shader | awk -f "$json_reader" |
        awk -F '\t' '$1 == "/str" { print $2 }')
    if active; then
        [[ $current == '[[EMPTY]]' || -z $current || $current == "$prefix"-* ]] ||
            fail 'Remove the active custom screen shader before using Night Light.'
        target="$prefix-$warmth.frag"
        if [[ ! -r $target ]]; then
            green=$((1000 - warmth * 2))
            blue=$((1000 - warmth * 6))
            atomic_write "$target" <<SHADER
#version 300 es
precision mediump float;
uniform sampler2D tex;
in vec2 v_texcoord;
out vec4 fragColor;
void main() {
    vec4 pixel = texture(tex, v_texcoord);
    fragColor = vec4(pixel.rgb * vec3(1.0, 0.$green, 0.$blue), pixel.a);
}
SHADER
        fi
    elif [[ $current != "$prefix"-* ]]; then
        return 0
    fi
    [[ $current != "$target" ]] || return 0
    reply=$(hyprctl eval "hl.config({ decoration = { screen_shader = $(json_string "$target") } })")
    [[ $reply == ok ]] || fail "${reply:-Could not update Night Light.}"
}

case "${1:-}" in
    status)
        supported=false enabled=false
        if available; then supported=true; fi
        if active; then enabled=true; fi
        printf '{"available":%s,"active":%s,"mode":"%s","warmth":%s,"start":"%s","end":"%s"}\n' \
            "$supported" "$enabled" "$mode" "$warmth" "$start" "$end"
        ;;
    sync) apply ;;
    set|toggle)
        mkdir -p -- "$state_dir"
        if [[ $1 == set ]]; then
            (($# == 5)) && valid "$2" "$3" "$4" "$5" || fail 'Choose a mode, warmth, and two different times in HH:MM format.'
            mode=$2 warmth=$((10#$3)) start=$4 end=$5
        elif active; then
            mode=off
        else
            mode=on
        fi
        pending=$(mktemp -- "$preferences.XXXXXX")
        trap 'rm -f -- "$pending"' EXIT
        printf '%s %s %s %s\n' "$mode" "$warmth" "$start" "$end" >"$pending"
        apply
        mv -fT -- "$pending" "$preferences"
        ;;
    *) exit 2 ;;
esac
