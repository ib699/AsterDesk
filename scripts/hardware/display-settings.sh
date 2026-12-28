# Display status and the preview transaction. Sourced only by the Settings interface.
encode_modes() {
    local output=$1 sep='' candidate
    printf '['
    for candidate in ${modes[$output]}; do
        printf '%s%s' "$sep" "$(json_string "$candidate")"; sep=,
    done
    printf ']'
}
display_status() {
    local output sep='' live_mode x y geometry_value relative hint range w h
    printf '{"layout":%s,"side":%s,"single":%s,"primary":%s,"mirrorResolution":%s,"mirrorZoom":%s,"monitors":[' \
        "$(json_string "$layout")" "$(json_string "$side")" "$(json_string "$single")" "$(json_string "$primary")" \
        "$(json_string "${preference[/mirror/resolution]:-auto}")" "$(json_string "${preference[/mirror/zoom]:-100}")"
    for output in "${monitors[@]}"; do
        hint=${primary_hint[$output]:-false}
        geometry_value=${geometry[$output]:-}
        x=0 y=0 relative=100
        if [[ $geometry_value =~ ^([0-9]+)x([0-9]+):([+-]?[0-9]+):([+-]?[0-9]+)$ ]]; then
            x=${BASH_REMATCH[3]#+} y=${BASH_REMATCH[4]#+}
            range=${BASH_REMATCH[1]}
            if [[ ${current[$output]:-} =~ ^([0-9]+)x ]] && ((range)); then
                relative=$((100 * BASH_REMATCH[1] / range))
            fi
        fi
        live_mode=${current[$output]:-}
        w=${width_mm[$output]:-0}
        h=${height_mm[$output]:-0}
        if [[ ! $w =~ ^[1-9][0-9]{1,3}$ || ! $h =~ ^[1-9][0-9]{1,3}$ ]]; then w=0 h=0; fi
        printf '%s{"name":%s,"description":%s,"active":%s,"focus":%s,"x":%d,"y":%d,"mode":%s,"resolution":%s,"scale":%s,"zoom":%s,"widthMm":%d,"heightMm":%d,"rotated":%s,"builtin":%s,"modes":' \
            "$sep" "$(json_string "$output")" "$(json_string "${description[$output]:-$output}")" \
            "$([[ -n $geometry_value ]] && printf true || printf false)" "$hint" "$x" "$y" \
            "$(json_string "$live_mode")" "$(json_string "${preference[/monitors/$output/resolution]:-auto}")" \
            "$(json_string "${live_scale[$output]:-$relative}")" "$(json_string "${preference[/monitors/$output/zoom]:-${preference[/zoom]:-0}}")" \
            "$w" "$h" "${rotated[$output]:-false}" "$(builtin_display "$output" && printf true || printf false)"
        encode_modes "$output"
        printf '}'; sep=,
    done
    printf ']}\n'
}
save_preferences() {
    local output field root_sep='' global_zoom
    global_zoom=${preference[/zoom]:-0}
    printf '{"layout":%s,"external_side":%s,"single_output":%s,"zoom":%s,"mirror":{"resolution":%s,"zoom":%s},"monitors":{' \
        "$(json_string "$layout")" "$(json_string "$side")" "$(json_string "$single")" \
        "$(json_string "$global_zoom")" "$(json_string "${preference[/mirror/resolution]:-auto}")" \
        "$(json_string "${preference[/mirror/zoom]:-100}")"
    local -A saved_outputs=()
    for field in "${!preference[@]}"; do
        if [[ $field =~ ^/monitors/([A-Za-z0-9_.-]+)/(resolution|zoom)$ ]]; then saved_outputs["${BASH_REMATCH[1]}"]=1; fi
    done
    for output in "${!saved_outputs[@]}"; do
        printf '%s"%s":{"resolution":%s,"zoom":%s}' "$root_sep" "$output" \
            "$(json_string "${preference[/monitors/$output/resolution]:-auto}")" \
            "$(json_string "${preference[/monitors/$output/zoom]:-$global_zoom}")"
        root_sep=,
    done
    printf '}}\n'
}
check_zoom() {
    local value=$1
    [[ $value =~ ^(0|[1-9][0-9]{1,2})$ ]] && ((value == 0 || (value >= 50 && value <= 200))) ||
        { printf 'Scale must be 50–200%% or Automatic.\n' >&2; return 2; }
}
preview_output() {
    local output=$1 mode=$2 zoom=$3
    if [[ ! $output =~ ^[A-Za-z0-9_.-]+$ || ! -v modes[$output] ]]; then
        printf 'The selected display is unavailable.\n' >&2
        return 2
    fi
    if [[ $mode != auto && ( ! $mode =~ ^[0-9]{1,5}x[0-9]{1,5}[A-Za-z0-9_.-]*$ ||
        " ${modes[$output]} " != *" $mode "* ) ]]; then
        printf 'This display does not advertise that resolution.\n' >&2
        return 2
    fi
    check_zoom "$zoom"
    preference[/monitors/$output/resolution]=$mode
    preference[/monitors/$output/zoom]=$zoom
}
preview_options() {
    if (($# < 5 || ($# - 5) % 3 != 0)); then
        printf 'Choose a layout, position, display, resolution, and scale.\n' >&2
        return 2
    fi
    local selected=$3 resolution=$4 zoom=$5
    layout=$1 side=$2
    shift 5
    if [[ ! $layout =~ ^(extend|mirror|primary-only|external-only|single)$ || ! $side =~ ^(left|right)$ ||
        ! $selected =~ ^[A-Za-z0-9_.-]+$ || ! -v modes[$selected] ]]; then
        printf 'Choose valid display settings.\n' >&2
        return 2
    fi
    single=''
    if [[ $layout == single || $layout == external-only ]]; then single=$selected; fi
    if [[ $layout == mirror ]]; then
        if (($#)) || [[ ! $resolution =~ ^(auto|[0-9]{1,5}x[0-9]{1,5}[A-Za-z0-9_.-]*)$ ]]; then
            printf 'Choose a resolution shared by all displays.\n' >&2
            return 2
        fi
        check_zoom "$zoom"
        preference[/mirror/resolution]=$resolution
        preference[/mirror/zoom]=$zoom
    else
        preview_output "$selected" "$resolution" "$zoom"
        while (($#)); do preview_output "$1" "$2" "$3"; shift 3; done
    fi
}

rollback_hyprland() {
    local output
    local -a disabled_rules=()
    for output in "${monitors[@]}"; do
        if [[ ${restore_rule[$output]:-} ]]; then printf '%s\n' "${restore_rule[$output]}"
        else disabled_rules+=("hl.monitor({output=\"$output\",disabled=true})"); fi
    done
    if ((${#disabled_rules[@]})); then printf '%s\n' "${disabled_rules[@]}"; fi
}
rollback_display() {
    if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
        hyprctl eval "$previous" >/dev/null
    elif ((${#xrollback[@]})); then
        if ! xrandr "${xrollback[@]}" >/dev/null; then
            flock -u 9
            "$0" --hotplug >&2
        fi
    fi
}
preview_display() {
    local previous='' choice=''
    local -a xrollback=()
    if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
        previous=$(rollback_hyprland)
        [[ -n $previous ]] || return 1
    else
        local details arguments
        details=$(xrandr --verbose)
        arguments=$(awk -f "$(dirname -- "$0")/xrandr-rollback.awk" <<< "$details")
        mapfile -t xrollback <<< "$arguments"
    fi
    # Keep the display lock while the UI counts down. EOF or process termination restores the live layout.
    trap 'rollback_display || :' EXIT
    trap 'exit 1' HUP TERM INT
    if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then apply_hyprland; else apply_xrandr; fi
    printf '{"ready":true}\n'
    if IFS= read -r -t 10 choice && [[ $choice == keep ]]; then
        mkdir -p -- "${state%/*}"
        local pending
        pending=$(mktemp "$state.XXXXXX")
        if ! save_preferences > "$pending"; then rm -f -- "$pending"; return 1; fi
        if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
            if ! printf '%s' "$plan" | atomic_write "${state%/*}/monitors.lua"; then rm -f -- "$pending"; return 1; fi
        fi
        mv -fT -- "$pending" "$state"
        trap - EXIT HUP TERM INT
        printf '{"kept":true}\n'
    else
        rollback_display
        trap - EXIT HUP TERM INT
        printf '{"kept":false}\n'
    fi
}
