#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)
source "$root/scripts/lib/runtime.sh"
preferences="$state_dir/keyboard-layouts"
rules="${XKB_CONFIG_ROOT:-/usr/share/X11/xkb}/rules/base.lst"
default_layouts=us,ir
layout_pattern='^[a-zA-Z0-9_]+(,[a-zA-Z0-9_]+)*$'

error() { printf '%s\n' "$*" >&2; exit 1; }

catalog() {
    [[ -r $rules ]] || error 'The keyboard layout catalog is missing. Install xkeyboard-config.'
    awk '
        /^! layout/ { layouts = 1; next }
        layouts && /^!/ { exit }
        layouts && NF > 1 {
            code = $1
            sub(/^[[:space:]]*[^[:space:]]+[[:space:]]+/, "")
            print code "\t" $0
        }
    ' "$rules"
}

saved_layouts() {
    local value
    if [[ -r $preferences ]] && IFS= read -r value <"$preferences" && [[ $value =~ $layout_pattern ]]; then
        printf '%s\n' "$value"
    fi
}

x11_layout() {
    setxkbmap -query | awk '$1 == "layout:" { print $2; exit }'
}

hypr_layouts() {
    hyprctl -j getoption input:kb_layout | awk -f "$json_reader" |
        awk -F '\t' '$1 == "/str" { gsub(/"/, "", $2); print $2; exit }'
}

set_layouts() {
    local layouts=$1 reply
    if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
        reply=$(hyprctl eval "hl.config({ input = { kb_layout = '$layouts', kb_variant = '' } })") ||
            error "${reply:-Could not apply keyboard layouts in Hyprland.}"
        [[ $reply == 'ok' ]] || error "${reply:-Could not apply keyboard layouts in Hyprland.}"
    elif [[ -n ${DISPLAY:-} ]]; then
        setxkbmap -layout "${layouts%%,*}" -variant ''
    else
        error 'Open AsterDesk Settings from a running desktop session.'
    fi
}

pending=
case "${1:-}" in
    list)
        entries=$(catalog)
        while IFS=$'\t' read -r code name; do
            printf '{"code":%s,"name":%s}\n' "$(json_string "$code")" "$(json_string "$name")"
        done <<<"$entries"
        ;;
    status)
        layouts=$(saved_layouts)
        if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
            live=$(hypr_layouts)
            if [[ $live =~ $layout_pattern ]]; then layouts=$live; fi
        fi
        printf '{"layouts":%s}\n' "$(json_string "${layouts:-$default_layouts}")"
        ;;
    apply)
        shift
        (($#)) || error 'Keep at least one keyboard layout.'
        entries=$(catalog)
        declare -A seen=()
        for code in "$@"; do
            [[ $code =~ ^[a-zA-Z0-9_]+$ && $'\n'$entries == *$'\n'"$code"$'\t'* ]] ||
                error "Unknown keyboard layout: $code"
            [[ ! ${seen[$code]+yes} ]] || error "Duplicate keyboard layout: $code"
            seen[$code]=1
        done
        # XKB supports up to four groups in one keymap.
        (($# <= 4)) || error 'Choose up to four keyboard layouts.'
        layouts=$(IFS=,; printf '%s' "$*")
        mkdir -p -- "$state_dir"
        pending=$(mktemp -- "$preferences.XXXXXX")
        trap 'rm -f -- "$pending"' EXIT
        printf '%s\n' "$layouts" >"$pending"
        set_layouts "$layouts"
        mv -fT -- "$pending" "$preferences"
        if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
            hyprctl eval "hl.dispatch(hl.dsp.event('asterdesk-keyboard'))" >/dev/null || :
        fi
        ;;
    restore)
        layouts=$(saved_layouts)
        if [[ -n $layouts ]]; then set_layouts "$layouts"; fi
        ;;
    next)
        layouts=$(saved_layouts)
        IFS=, read -ra choices <<<"${layouts:-$default_layouts}"
        current=$(x11_layout)
        next=${choices[0]}
        for i in "${!choices[@]}"; do
            if [[ ${choices[i]} == "$current" ]]; then
                next=${choices[(i+1)%${#choices[@]}]}
                break
            fi
        done
        if [[ $current != "$next" ]]; then set_layouts "$next"; fi
        ;;
    *) error 'Use list, status, apply, restore, or next.' ;;
esac
