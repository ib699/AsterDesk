# Eww state and expansion shared by the radio commands.
update_panel() {
    [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]] || eww update "$@" >/dev/null 2>&1 || :
}

panel_var() {
    [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]] || eww get "$1" 2>/dev/null || :
}

panel_open() {
    [[ $(panel_var qs_section_expanded) == true && $(panel_var qs_section) == "$1" ]]
}

toggle_section() {
    local section=$1 window height current
    read -r window height < <(asterdesk --quick-settings-geometry 2>/dev/null) || return 1
    if [[ $(panel_var qs_section_expanded) == true ]]; then
        current=$(panel_var qs_section)
        update_panel qs_section_expanded=false qs_disconnect_target=
        sleep .18
        [[ $(panel_var qs_section_expanded) == false ]] || return 1
        asterdesk --quick-settings-geometry "$(panel_var qs_section_window)" "$(panel_var qs_section_height)" >/dev/null 2>&1 || :
        [[ $current != "$section" ]] || return 1
        read -r window height < <(asterdesk --quick-settings-geometry 2>/dev/null) || return 1
    fi
    if [[ $section == power ]]; then
        update_panel qs_confirm=
    else
        update_panel "qs_${section}_notice="
    fi
    update_panel "qs_section=$section" qs_section_expanded=true qs_disconnect_target= \
        "qs_section_window=$window" "qs_section_height=$height"
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    toggle_section power || :
fi
