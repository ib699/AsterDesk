#!/usr/bin/env bash
# Apply the saved desktop layout at login, after hotplug, or on Alt+P.
set -euo pipefail

source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/runtime.sh"
interface=${1:---hotplug}
case $interface in
    --hotplug|--status|--preview) shift "$(( $# > 0 ))" ;;
    --help|-h) printf 'Usage: %s [--hotplug|--status|--preview LAYOUT SIDE OUTPUT MODE ZOOM [OUTPUT MODE ZOOM ...]]\n' "$0"; exit 0 ;;
    *) exit 2 ;;
esac
if [[ $interface != --hotplug ]]; then
    source "$(dirname -- "${BASH_SOURCE[0]}")/display-settings.sh"
fi

declare -A preference=() modes=() preferred=() current=() geometry=()
declare -A primary_hint=() at_60=() supports_60=() description=() live_scale=() restore_rule=()
declare -A width_mm=() height_mm=() rotated=()
declare -a monitors=() ordered=()
layout=extend single='' side=right
state="$state_dir/displays.json"
lock=displays
if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
    state="$state_dir/hyprland/displays.json"
    [[ $interface != --hotplug || -s $state ]] || exit 0
    lock=hypr-displays
fi

mkdir -p -- "$runtime_dir"
if [[ $interface != --status ]]; then
    exec 9>"$runtime_dir/asterdesk-$lock.lock"
    if ! flock -n 9; then
        [[ $interface == --hotplug ]] && exit 0
        printf 'Another display change is in progress.\n' >&2
        exit 1
    fi
fi
if [[ -r $state ]]; then
    fields=$(awk -f "$json_reader" "$state")
    while IFS=$'\t' read -r field value; do
        if [[ $field == /* ]]; then preference[$field]=$value; fi
    done <<< "$fields"
    layout=${preference[/layout]:-extend}
    single=${preference[/single_output]:-}
    side=${preference[/external_side]:-right}
    if [[ $layout == primary-only && -n $single && $single != null ]]; then layout=single; fi
fi
if [[ $interface == --hotplug && -n ${HYPRLAND_INSTANCE_SIGNATURE:-} && ${#preference[@]} == 0 ]]; then exit 0; fi

builtin_display() { [[ $1 == eDP* || $1 == LVDS* || $1 == DSI* ]]; }
add_mode() {
    local output=$1 mode=$2
    if [[ " ${modes[$output]:-} " != *" $mode "* ]]; then modes[$output]="${modes[$output]:-} $mode"; fi
    if [[ ! -v preferred[$output] ]]; then preferred[$output]=$mode; fi
}

read_hyprland() {
    local json fields path value id output mode refresh scale x y transform mirror extra
    local -A devices=() focus=() disabled=() widths=() heights=() meta=()
    local -a indices=()
    json=$(hyprctl -j monitors all)
    fields=$(awk -f "$json_reader" <<< "$json")
    while IFS=$'\t' read -r path value; do
        [[ $path =~ ^/([0-9]+)/(.+)$ ]] || continue
        id=${BASH_REMATCH[1]}
        case ${BASH_REMATCH[2]} in
            name) if [[ $value =~ ^[A-Za-z0-9_.-]+$ ]]; then devices[$id]=$value; indices+=("$id"); fi ;;
            focused) focus[$id]=$value ;;
            disabled) disabled[$id]=$value ;;
            width) widths[$id]=$value ;;
            height) heights[$id]=$value ;;
            description|x|y|scale|refreshRate|transform|mirrorOf|physicalWidth|physicalHeight)
                meta[$id/${BASH_REMATCH[2]}]=$value ;;
            availableModes/*)
                if [[ $value =~ ^([0-9]{1,5}x[0-9]{1,5}) ]]; then add_mode "$id" "${BASH_REMATCH[1]}"; fi ;;
        esac
    done <<< "$fields"
    for id in "${indices[@]}"; do
        output=${devices[$id]}
        mode="${widths[$id]:-0}x${heights[$id]:-0}"
        if [[ ! -v modes[$id] && ${disabled[$id]:-false} == false && $mode =~ ^[1-9][0-9]{0,4}x[1-9][0-9]{0,4}$ ]]; then add_mode "$id" "$mode"; fi
        [[ -v modes[$id] ]] || continue
        monitors+=("$output")
        modes[$output]=${modes[$id]}
        preferred[$output]=${preferred[$id]}
        primary_hint[$output]=${focus[$id]:-false}
        description[$output]=${meta[$id/description]:-$output}
        if [[ $interface == --status ]]; then
            width_mm[$output]=${meta[$id/physicalWidth]:-0}
            height_mm[$output]=${meta[$id/physicalHeight]:-0}
            if [[ ${meta[$id/transform]:-0} =~ ^[1357]$ ]]; then rotated[$output]=true; fi
        fi
        if [[ $interface == --hotplug || ${disabled[$id]:-false} == true ]]; then continue; fi
        current[$output]=$mode
        x=${meta[$id/x]:-0} y=${meta[$id/y]:-0} scale=${meta[$id/scale]:-1}
        refresh=${meta[$id/refreshRate]:-60} transform=${meta[$id/transform]:-0}
        mirror=${meta[$id/mirrorOf]:-none}
        if [[ $mode =~ ^[0-9]+x[0-9]+$ && $scale =~ ^[0-9]+([.][0-9]+)?$ && $refresh =~ ^[0-9]+([.][0-9]+)?$ &&
              $transform =~ ^[0-7]$ && $x =~ ^-?[0-9]+$ && $y =~ ^-?[0-9]+$ ]]; then
            geometry[$output]="$mode:$x:$y"
            live_scale[$output]=$(awk -v scale="$scale" 'BEGIN { printf "%.0f", 100*scale }')
            extra=''
            if [[ $mirror != none && $mirror =~ ^[A-Za-z0-9_.-]+$ ]]; then extra=",mirror=\"$mirror\""; fi
            printf -v 'restore_rule[$output]' 'hl.monitor({output="%s",mode="%s@%s",scale=%s,position="%sx%s",transform=%s%s})' \
                "$output" "$mode" "$refresh" "$scale" "$x" "$y" "$transform" "$extra"
        fi
    done
}

read_xrandr() {
    local data row output='' mode rates x
    local -a candidates=() active=() inactive=()
    data=$(LC_ALL=C xrandr --query)
    [[ $data =~ maximum\ ([0-9]+)\ x\ ([0-9]+) ]] || return 1
    max_width=${BASH_REMATCH[1]} max_height=${BASH_REMATCH[2]}
    while IFS= read -r row; do
        if [[ $row =~ ^([A-Za-z0-9_.-]+)\ (connected|disconnected|unknown\ connection)(\ |$) ]]; then
            output=${BASH_REMATCH[1]} link=${BASH_REMATCH[2]}
            if [[ $row =~ ([0-9]+x[0-9]+)([+-][0-9]+)([+-][0-9]+) ]]; then
                geometry[$output]="${BASH_REMATCH[1]}:${BASH_REMATCH[2]}:${BASH_REMATCH[3]}"
            fi
            if [[ $link == disconnected ]]; then
                output=''
            elif [[ $link == connected || -v geometry[$output] ]]; then
                candidates+=("$output")
                if [[ $row == *' primary '* ]]; then primary_hint[$output]=true; fi
                if [[ $interface == --status ]]; then
                    if [[ $row =~ ([0-9]+)mm[[:space:]]+x[[:space:]]+([0-9]+)mm ]]; then
                        width_mm[$output]=${BASH_REMATCH[1]}
                        height_mm[$output]=${BASH_REMATCH[2]}
                    fi
                    if [[ $row =~ [+-][0-9]+[+-][0-9]+[[:space:]]+(left|right)[[:space:]] ]]; then rotated[$output]=true; fi
                fi
            else
                output=''
            fi
        elif [[ -n $output && $row =~ ^[[:space:]]+([0-9]{1,5}x[0-9]{1,5}[^[:space:]]*)[[:space:]]+(.+)$ ]]; then
            mode=${BASH_REMATCH[1]} rates=${BASH_REMATCH[2]}
            add_mode "$output" "$mode"
            if [[ $rates == *+* && ${preferred[$output]} != *+ ]]; then preferred[$output]="$mode+"; fi
            if [[ $rates == *\** ]]; then current[$output]=$mode; fi
            if [[ $mode == 1920x1080 ]]; then
                if [[ $rates =~ (^|[[:space:]])60(\.0+)?[+*]*([[:space:]]|$) ]]; then supports_60[$output]=true; fi
                if [[ $rates =~ (^|[[:space:]])60(\.0+)?\*\+?([[:space:]]|$) ]]; then at_60[$output]=true; fi
            fi
        fi
    done <<< "$data"
    for output in "${candidates[@]}"; do
        [[ -v modes[$output] ]] || continue
        preferred[$output]=${preferred[$output]%+}
        if [[ -v geometry[$output] ]]; then
            x=${geometry[$output]%:*}
            x=${x##*:}
            active+=("${x#+} $output")
        else
            inactive+=("$output")
        fi
    done
    if ((${#active[@]})); then
        while read -r x output; do monitors+=("$output"); done < <(printf '%s\n' "${active[@]}" | LC_ALL=C sort -s -n)
    fi
    if ((${#inactive[@]})); then monitors+=("${inactive[@]}"); fi
}

pick_primary() {
    local output fallback='' active=''
    for output in "$@"; do
        fallback=${fallback:-$output}
        if builtin_display "$output"; then primary=$output; return; fi
        if [[ -z $active && ${primary_hint[$output]:-false} == true ]]; then active=$output; fi
    done
    primary=${active:-$fallback}
}

order_displays() {
    local output
    local -a candidates=()
    if [[ $layout == single || $layout == external-only ]]; then
        for output in "${monitors[@]}"; do
            if [[ $layout == external-only ]] && builtin_display "$output"; then continue; fi
            if [[ $output == "$single" ]]; then primary=$output; break; fi
            candidates+=("$output")
        done
        if [[ -z $primary && ${#candidates[@]} -gt 0 ]]; then pick_primary "${candidates[@]}"; fi
    fi
    if [[ -z $primary ]]; then pick_primary "${monitors[@]}"; fi
    ordered=("$primary")
    if [[ $layout == extend || $layout == mirror ]]; then
        for output in "${monitors[@]}"; do
            if [[ $output != "$primary" ]]; then ordered+=("$output"); fi
        done
    fi
}

choose_mirror_mode() {
    [[ $layout == mirror && ${#ordered[@]} -gt 1 ]] || return 0
    local mode output all best=0
    for mode in ${modes[$primary]}; do
        all=true
        for output in "${ordered[@]}"; do
            if [[ " ${modes[$output]} " != *" $mode "* ]]; then all=false; break; fi
        done
        if [[ $all == true && $mode =~ ^([0-9]{1,5})x([0-9]{1,5}) ]]; then
            if [[ $mode == "${preference[/mirror/resolution]:-}" ]]; then shared=$mode; return; fi
            if ((10#${BASH_REMATCH[1]} * 10#${BASH_REMATCH[2]} > best)); then
                best=$((10#${BASH_REMATCH[1]} * 10#${BASH_REMATCH[2]}))
                shared=$mode
            fi
        fi
    done
}

target() {
    local output=$1 requested
    requested=${preference[/monitors/$output/resolution]:-}
    zoom=${preference[/monitors/$output/zoom]:-${preference[/zoom]:-0}}
    mode=${preferred[$output]}
    if [[ -n $requested && " ${modes[$output]} " == *" $requested "* ]]; then
        mode=$requested
    elif [[ -z ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
        if [[ $output == DP-2 && " ${modes[$output]} " == *" 1920x1080 "* ]]; then
            mode=1920x1080
        elif [[ -z $requested && $layout != mirror ]]; then
            mode=${current[$output]:-$mode}
        fi
    fi
    if [[ -n $shared ]]; then mode=$shared; zoom=${preference[/mirror/zoom]:-100}; fi
    if [[ ! $zoom =~ ^[1-9][0-9]{1,2}$ ]] || ((zoom<50 || zoom>200)); then zoom=0; fi
    [[ $mode =~ ^([1-9][0-9]{0,4})x([1-9][0-9]{0,4}) ]] || return 1
    native_w=${BASH_REMATCH[1]} native_h=${BASH_REMATCH[2]}
}

apply_hyprland() {
    local output x=0 step best score best_score expr mirror
    plan=''
    for output in "${ordered[@]}"; do
        target "$output"
        best=120 best_score=100000
        for ((step=60;step<=240;step++)); do
            if ((native_w*120%step || native_h*120%step)); then continue; fi
            score=$((step*5-${zoom:-100}*6))
            if ((zoom==0)); then score=$((step*5-600)); fi
            if ((score<0)); then score=$((-score)); fi
            if ((score<best_score)); then best=$step; best_score=$score; fi
        done
        mirror=''
        if [[ -n $shared && $output != "$primary" ]]; then mirror=",mirror=\"$primary\""; fi
        printf -v expr 'hl.monitor({output="%s",mode="%s",scale=%d/120,position="%dx0"%s})' "$output" "$mode" "$best" "$x" "$mirror"
        plan+="$expr"$'\n'
        if [[ -z $shared ]]; then x=$((x+native_w*120/best)); fi
    done
    if [[ $layout != extend && $layout != mirror ]]; then
        for output in "${monitors[@]}"; do
            if [[ $output != "$primary" ]]; then plan+="hl.monitor({output=\"$output\",disabled=true})"$'\n'; fi
        done
    fi
    result=$(hyprctl eval "$plan")
    if [[ $result != ok ]]; then printf '%s\n' "$result" >&2; return 1; fi
    if [[ $interface == --hotplug ]]; then printf '%s' "$plan" | atomic_write "${state%/*}/monitors.lua"; fi
}

apply_xrandr() {
    local output x=0 tallest=0 w h wanted_rate changed=false
    local -a options=()
    for output in "${!geometry[@]}"; do
        if [[ " ${ordered[*]} " != *" $output "* ]]; then
            options+=(--output "$output" --off)
            changed=true
        fi
    done
    for output in "${ordered[@]}"; do
        target "$output"
        w=$native_w h=$native_h wanted_rate=''
        if ((zoom)); then w=$(((w*100+zoom/2)/zoom)); h=$(((h*100+zoom/2)/zoom)); fi
        if [[ -z $shared && $output == DP-2 && $mode == 1920x1080 ]]; then
            if ((zoom==0)); then w=2400 h=1350; fi
            if [[ -v supports_60[$output] ]]; then wanted_rate=60; fi
        elif ((zoom==0)) && [[ -z $shared && $layout != mirror && ! -v preference[/monitors/$output/zoom] && ! -v preference[/zoom] && ${current[$output]:-} == "$mode" && -v geometry[$output] ]]; then
            IFS=x read -r w h <<< "${geometry[$output]%%:*}"
        fi
        options+=(--output "$output" --pos "${x}x0")
        if [[ $output == "$primary" ]]; then
            options+=(--primary)
            if [[ ! -v primary_hint[$output] ]]; then changed=true; fi
        fi
        if [[ ${current[$output]:-} != "$mode" || ${geometry[$output]:-} != "$w"x"$h":* || ( -n $wanted_rate && ! -v at_60[$output] ) ]]; then
            options+=(--mode "$mode" --rotate normal --scale-from "${w}x$h")
            if [[ -n $wanted_rate ]]; then options+=(--rate "$wanted_rate"); fi
            changed=true
        fi
        if [[ ${geometry[$output]:-} != *":+$x:+0" ]]; then changed=true; fi
        if [[ -z $shared ]]; then x=$((x+w)); fi
        if ((h>tallest)); then tallest=$h; fi
    done
    if [[ -n $shared ]]; then x=$w; fi
    if ((x>max_width || tallest>max_height)); then
        printf 'The combined desktop exceeds the graphics limit.\n' >&2
        return 1
    fi
    if [[ $changed == true ]]; then
        if [[ $interface == --preview ]]; then
            local -a dry=()
            local argument
            for argument in "${options[@]}"; do if [[ $argument != --primary ]]; then dry+=("$argument"); fi; done
            LC_ALL=C xrandr --dryrun "${dry[@]}" >/dev/null || return 1
        fi
        LC_ALL=C xrandr "${options[@]}" >/dev/null
    fi
}

primary='' shared=''
if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then read_hyprland; else read_xrandr; fi
if ((${#monitors[@]} == 0)); then
    if [[ $interface == --status ]]; then display_status; fi
    exit 0
fi
if [[ $interface == --preview ]]; then preview_options "$@"; fi
if [[ $interface == --status ]]; then
    pick_primary "${monitors[@]}"
    display_status
    exit 0
fi
order_displays
choose_mirror_mode
if [[ $interface == --preview && $layout == mirror && ${#ordered[@]} > 1 ]]; then
    if [[ -z $shared ]]; then
        printf 'These displays have no shared resolution.\n' >&2
        exit 1
    fi
    requested_mirror=${preference[/mirror/resolution]:-auto}
    if [[ $requested_mirror != auto && $shared != "$requested_mirror" ]]; then
        printf 'The selected resolution is no longer shared by all displays.\n' >&2
        exit 1
    fi
fi
if [[ $side == left && ( $layout == extend || ( -z ${HYPRLAND_INSTANCE_SIGNATURE:-} && $layout == mirror && -z $shared ) ) ]]; then
    ordered=("${ordered[@]:1}" "$primary")
fi
if [[ $interface == --preview ]]; then preview_display
elif [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then apply_hyprland
else apply_xrandr
fi
