#!/usr/bin/env bash
# Native Settings commands shared by the Wayland and X11 window.
set -euo pipefail
export LC_ALL=C
root=$(cd -- "$(dirname -- "$0")/../.." && pwd -P)
source "$root/scripts/lib/runtime.sh"
config_dir=${XDG_CONFIG_HOME:-$HOME/.config}
data_dir=${XDG_DATA_HOME:-$HOME/.local/share}
section=${1:?} action=${2:?}
shift 2
die() { printf '%s\n' "$*" >&2; exit 1; }
emit() {
    local sep='' key
    printf '{'
    while (($#)); do
        key=$1
        printf '%s"%s":%s' "$sep" "$key" "$(json_string "$2")"
        sep=,
        shift 2
    done
    printf '}\n'
}
launch() {
    command -v "$1" >/dev/null || die "Install $1 to open the advanced settings."
    "$@" >/dev/null 2>&1 </dev/null &
}
eval_hypr() {
    local result
    result=$(hyprctl eval "$1")
    [[ $result == ok ]] || die "$result"
}
list_appearance() {
    local path name group title selected palette colors background surface accent detail rofi_theme
    local installed=0 total=0
    palette=$("$root/scripts/appearance/theme-menu.sh" --palette)
    selected="$root/assets/wallpapers/asterdesk.png"
    if [[ -r $state_dir/theme ]]; then
        { read -r; IFS= read -r path || :; } < "$state_dir/theme"
        if [[ -f $path ]]; then selected=$path; fi
    fi
    rofi_theme=$(sed -n 's/^[[:space:]]*@theme[[:space:]]*"\([^"]*\)".*/\1/p' "$config_dir/rofi/config.rasi" 2>/dev/null | tail -n1 || :)
    if [[ $rofi_theme == /* && -f $rofi_theme ]]; then rofi_theme=$(realpath -- "$rofi_theme"); fi
    emit kind state palette "$palette" wallpaper "$selected" \
        gtk "$(sed -n 's/^gtk-theme-name[[:space:]]*=[[:space:]]*//p' "$config_dir/gtk-3.0/settings.ini" 2>/dev/null | head -n1 || :)" \
        rofi "$rofi_theme"
    for path in "$root"/themes/bar/*; do
        name=${path##*/}
        [[ $name =~ ^[a-z0-9_-]+$ && -f $path ]] || continue
        colors=$(awk -F= '$2 ~ /^#[a-fA-F0-9]{6}$/ { c[$1]=$2 }
            END { print c["black"], c["grey"], c["accent"] ? c["accent"] : c["blue"], c["green"] }' "$path")
        read -r background surface accent detail <<< "$colors"
        emit kind palette name "$name" color "$accent" background "$background" surface "$surface" detail "$detail"
    done
    emit kind wallpaper name "AsterDesk" path "$root/assets/wallpapers/asterdesk.png" group all
    while IFS=$'\t' read -r group name _; do
        total=$((total + 1))
        path="$root/assets/wallpapers/ml4w/$name"
        [[ -f $path ]] || continue
        installed=$((installed + 1))
        title=${name%.*}
        title=${title//[_-]/ }
        emit kind wallpaper name "$title" path "$path" group "$group"
    done < "$root/themes/wallpapers.tsv"
    emit kind collection installed "$installed" total "$total"
    local -A seen=()
    local greeter=/etc/lightdm/web-greeter.toml
    local backgrounds
    backgrounds=$(sed -nE 's/^[[:space:]]*background-images-dir[[:space:]]*=[[:space:]]*"([^"]+)".*/\1/p' "$greeter" 2>/dev/null | head -n1 || :)
    local -a galleries=(/usr/share/web-greeter/themes/shikai/assets/media/wallpapers)
    if [[ $backgrounds == /* ]]; then galleries+=("$backgrounds"); fi
    local directory
    for directory in "${galleries[@]}"; do
        for path in "$directory"/*; do
            [[ -f $path && ${path,,} =~ \.(png|jpe?g|webp|avif)$ ]] || continue
            path=$(realpath -- "$path")
            [[ ! -v seen[$path] ]] || continue
            seen[$path]=1
            name=${path##*/}; name=${name%.*}
            if [[ $name =~ ^Wallpaper([0-9]+)$ ]]; then name=${BASH_REMATCH[1]}; fi
            emit kind wallpaper name "Shikai $name" path "$path" group shikai
        done
    done
    seen=()
    for path in "$root"/dwm/rofi/themes/*.rasi "$config_dir"/rofi/themes/*.rasi /usr/share/rofi/themes/*.rasi; do
        [[ -f $path ]] || continue
        path=$(realpath -- "$path")
        [[ ! -v seen[$path] ]] || continue
        seen[$path]=1
        name=${path##*/}
        emit kind rofi name "${name%.rasi}" path "$path"
    done
    seen=()
    for path in "$root"/themes/gtk/* "$data_dir"/themes/* "$HOME"/.themes/* /usr/share/themes/*; do
        [[ -d $path/gtk-3.0 ]] || continue
        name=${path##*/}
        [[ ! -v seen[$name] ]] || continue
        seen[$name]=1
        emit kind gtk name "$name" path "$path"
    done
    for name in Adwaita Adwaita-dark; do
        if [[ ! -v seen[$name] ]]; then emit kind gtk name "$name" path ''; fi
    done
}

set_rofi() {
    local theme=$1 file="$config_dir/rofi/config.rasi" data
    [[ -f $theme && $theme == /*.rasi && $theme != *$'\n'* ]] || die "Choose an existing Rofi theme."
    mkdir -p -- "${file%/*}"
    theme=${theme//\\/\\\\}; theme=${theme//\"/\\\"}
    data=''
    if [[ -r $file ]]; then data=$(sed -E '/^[[:space:]]*@theme[[:space:]]+"/d' "$file"); fi
    { [[ -z $data ]] || printf '%s\n' "$data"; printf '@theme "%s"\n' "$theme"; } | atomic_write "$file"
}
set_gtk() {
    local name=$1 source=$2 file output
    [[ $name != *[/=$'\r'$'\n']* && -n $name ]] || die "Choose an existing GTK theme."
    if [[ $source == "$root"/themes/gtk/* ]]; then
        [[ -d $source/gtk-3.0 ]] || die "This GTK theme is missing."
        mkdir -p -- "$data_dir/themes"
        if [[ ! -e $data_dir/themes/$name && ! -L $data_dir/themes/$name ]]; then
            ln -s -- "$source" "$data_dir/themes/$name"
        fi
    fi
    for file in "$config_dir"/gtk-{3,4}.0/settings.ini; do
        mkdir -p -- "${file%/*}"
        local current=/dev/null
        if [[ -r $file ]]; then current=$file; fi
        awk -v theme="$name" '
            /^\[Settings\][[:space:]]*$/ { print; if (!seen++) print "gtk-theme-name=" theme; section=1; next }
            /^\[/ { section=0 }
            section && /^[[:space:]]*gtk-theme-name[[:space:]]*=/ { next }
            { print }
            END { if (!seen) print "[Settings]\ngtk-theme-name=" theme }
        ' "$current" | atomic_write "$file"
    done
    if command -v gsettings >/dev/null; then gsettings set org.gnome.desktop.interface gtk-theme "$name" 2>/dev/null || :; fi
}
profile_info() {
    local service listing out device unit
    profile_source='' profile_path='' profile_active='' profile_choices=() manager=''
    for service in org.freedesktop.UPower.PowerProfiles net.hadess.PowerProfiles; do
        out=$(gdbus call --system --timeout 2 --dest "$service" --object-path "/${service//.//}" \
            --method org.freedesktop.DBus.Properties.GetAll "$service" 2>/dev/null) || continue
        profile_active=$(sed -nE "s/.*'ActiveProfile': <'([^']+)'>.*/\1/p" <<< "$out")
        mapfile -t profile_choices < <(grep -oE "'Profile': <'[a-z0-9-]+'>" <<< "$out" | cut -d"'" -f4)
        if ((${#profile_choices[@]})); then profile_source=$service; return; fi
    done
    if [[ -r /sys/firmware/acpi/platform_profile_choices ]]; then
        profile_path=/sys/firmware/acpi/platform_profile
        listing=/sys/firmware/acpi/platform_profile_choices
    else
        local -a nodes=()
        for device in /sys/class/platform-profile/*; do
            if [[ -r $device/profile && -r $device/choices ]]; then nodes+=("$device"); fi
        done
        if ((${#nodes[@]} == 1)); then profile_path=${nodes[0]}/profile; listing=${nodes[0]}/choices; else return 0; fi
    fi
    profile_active=$(<"$profile_path")
    profile_source=firmware
    for unit in tlp tuned auto-cpufreq; do
        if systemctl is-active --quiet "$unit.service"; then
            profile_source=managed; manager=$unit; return
        fi
    done
    read -ra profile_choices < "$listing" || :
}
battery_status() {
    local path name value status full design remaining rate unit idle active lock_minutes=0
    for path in /sys/class/power_supply/*; do
        [[ -r $path/type && $(<"$path/type") == Battery ]] || continue
        if [[ -r $path/present && $(<"$path/present") == 0 ]] || [[ -r $path/scope && $(<"$path/scope") == Device ]]; then continue; fi
        name=$(cat "$path/model_name" 2>/dev/null || printf '%s' "${path##*/}")
        value=$(cat "$path/capacity" 2>/dev/null || :)
        status=$(cat "$path/status" 2>/dev/null || :)
        if [[ -r $path/energy_full ]]; then unit=energy rate=power; else unit=charge rate=current; fi
        full=$(cat "$path/${unit}_full" 2>/dev/null || :)
        design=$(cat "$path/${unit}_full_design" 2>/dev/null || :)
        remaining=$(cat "$path/${unit}_now" 2>/dev/null || :)
        local health='' minutes='' draw
        draw=$(cat "$path/${rate}_now" 2>/dev/null || :)
        if [[ $full =~ ^[0-9]+$ && $design =~ ^[1-9][0-9]*$ ]]; then health=$((100 * full / design)); fi
        if [[ $draw =~ ^[1-9][0-9]*$ && $remaining =~ ^[0-9]+$ ]]; then
            if [[ $status == Discharging ]]; then minutes=$((60 * remaining / draw)); fi
            if [[ $status == Charging && $full =~ ^[0-9]+$ && $full -ge $remaining ]]; then minutes=$((60 * (full - remaining) / draw)); fi
        fi
        emit kind battery name "$name" percent "$value" status "$status" health "$health" minutes "$minutes"
    done
    profile_info
    idle=$(read_idle_timeout 2>/dev/null || printf 600)
    if [[ -z ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
        active=$(xset q 2>/dev/null || :)
        if [[ $active == *'DPMS is Disabled'* ]]; then
            idle=0
        else
            idle=$(awk '/Standby:/{ for (i=2;i<=6;i+=2) if ($i>0 && (!seconds || $i<seconds)) seconds=$i; print seconds+0 }' <<< "$active")
        fi
    fi
    if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} && -r $state_dir/lock-idle-minutes ]]; then
        lock_minutes=$(<"$state_dir/lock-idle-minutes")
        if [[ $lock_minutes =~ ^[0-9]{1,4}$ ]] && ((10#$lock_minutes <= 1440)); then
            lock_minutes=$((10#$lock_minutes))
        else
            lock_minutes=0
        fi
    fi
    emit kind settings profile "$profile_active" source "$profile_source" manager "$manager" idle "$idle" lockMinutes "$lock_minutes"
    for value in "${profile_choices[@]}"; do emit kind profile name "$value"; done
}
set_profile() {
    local choice=$1
    [[ $choice =~ ^[a-z0-9][a-z0-9-]*$ ]] || die "Choose an available power profile."
    profile_info
    [[ " ${profile_choices[*]} " == *" $choice "* ]] || die "That power profile is unavailable."
    if [[ $profile_source == firmware ]]; then
        if [[ -w $profile_path ]]; then
            printf '%s\n' "$choice" > "$profile_path"
        else
            alacritty -T "Authorize power profile" -e sh -c 'printf "%s\n" "$1" | sudo -- /usr/bin/tee "$2" >/dev/null' sh "$choice" "$profile_path"
        fi
        [[ $(<"$profile_path") == "$choice" ]] || die "The firmware did not apply that profile."
    else
        gdbus call --system --timeout 5 --dest "$profile_source" --object-path "/${profile_source//.//}" \
            --method org.freedesktop.DBus.Properties.Set "$profile_source" ActiveProfile "<'$choice'>" >/dev/null
    fi
}
pointer_status() {
    local speed=null scroll=null tap=null key output n
    if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
        for key in sensitivity touchpad:natural_scroll touchpad:tap_to_click; do
            output=$(hyprctl -j getoption "input:$key")
            if [[ $key == sensitivity ]]; then
                n=$(awk -f "$json_reader" <<< "$output" | awk -F'\t' '$1=="/float"{print $2}')
                [[ $n =~ ^-?[0-9]+([.][0-9]+)?$ ]] || die "Could not read pointer speed from Hyprland."
                speed=$(awk -v v="$n" 'BEGIN { printf "%.0f", v*100 }')
            else
                n=$(awk -f "$json_reader" <<< "$output" | awk -F'\t' '$1=="/bool" || $1=="/int" {print $2}')
                case $n in
                    true|1) n=1 ;;
                    false|0) n=0 ;;
                    *) die "Could not read the Hyprland touchpad setting $key." ;;
                esac
                case $key in
                    *natural_scroll) scroll=$n ;;
                    *tap_to_click) tap=$n ;;
                esac
            fi
        done
    else
        local id properties
        while read -r id; do
            properties=$(xinput list-props "$id" 2>/dev/null) || continue
            if [[ $speed == null ]]; then
                n=$(awk -F: '/libinput Accel Speed \(/ { printf "%.0f", $2*100; exit }' <<< "$properties")
                speed=${n:-null}
            fi
            if [[ $properties == *'libinput Tapping Enabled ('* ]]; then
                tap=$(awk -F': *' '/libinput Tapping Enabled \(/ { print $2; exit }' <<< "$properties")
                scroll=$(awk -F': *' '/libinput Natural Scrolling Enabled \(/ { print $2; exit }' <<< "$properties")
                break
            fi
        done < <(xinput list --short 2>/dev/null | sed -nE 's/.*id=([0-9]+)[[:space:]]+\[slave[[:space:]]+pointer.*/\1/p')
    fi
    printf '{"speed":%s,"scroll":%s,"tap":%s}\n' "$speed" "${scroll:-null}" "${tap:-null}"
}
set_pointer() {
    local speed=$1 scroll=$2 tap=$3 lua
    [[ $speed == null || ( $speed =~ ^-?(0|[1-9][0-9]{0,2})$ && $speed -ge -100 && $speed -le 100 ) ]] ||
        die "Invalid pointer speed."
    [[ $scroll =~ ^(0|1|null)$ && $tap =~ ^(0|1|null)$ ]] || die "Invalid touchpad settings."
    if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
        local values=(false true)
        [[ $speed != null && $scroll != null && $tap != null ]] || die "Could not read the compositor pointer settings."
        printf -v lua 'hl.config({input={sensitivity=%d/100,touchpad={natural_scroll=%s,tap_to_click=%s}}})' "$speed" "${values[scroll]}" "${values[tap]}"
        mkdir -p -- "$state_dir/hyprland"
        eval_hypr "$lua"
        printf '%s\n' "$lua" | atomic_write "$state_dir/hyprland/pointer.lua"
    else
        mkdir -p -- "$state_dir"
        printf '{"speed":%s,"scroll":%s,"tap":%s}\n' "$speed" "$scroll" "$tap" | atomic_write "$state_dir/pointer.json"
        "$root/scripts/hardware/restore-x11.sh" --pointer-only
    fi
}

save_window_controls() {
    if [[ $# != 4 || ! $1 =~ ^(left|right)$ ||
          ! $2 =~ ^[01]$ || ! $3 =~ ^[01]$ || ! $4 =~ ^[01]$ ]]; then
        die "Choose which window buttons to show and where to put them."
    fi
    mkdir -p -- "$state_dir"
    printf '%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4" | atomic_write "$state_dir/window-controls.tsv"
}

case "$section/$action" in
    appearance/list) list_appearance ;;
    appearance/apply) exec "$root/scripts/appearance/theme-menu.sh" --apply "$@" ;;
    appearance/download) exec "$root/scripts/appearance/theme-menu.sh" --download ;;
    appearance/rofi) set_rofi "$@" ;;
    appearance/preview-rofi) launch rofi -show drun -theme "$1" ;;
    appearance/gtk) set_gtk "$@" ;;
    appearance/window-controls) save_window_controls "$@" ;;
    usb/list|usb/mount|usb/unmount) exec "$root/scripts/hardware/usb-media.sh" "$action" "$@" ;;
    usb/automount-status)
        enabled=false
        if [[ -f $state_dir/usb-automount ]]; then enabled=true; fi
        available=false
        if command -v udiskie >/dev/null; then available=true; fi
        printf '{"enabled":%s,"available":%s}\n' "$enabled" "$available"
        ;;
    usb/automount)
        mkdir -p -- "$state_dir"
        if [[ $1 == on ]]; then
            command -v udiskie >/dev/null || die "Install udiskie to automatically mount USB drives."
            touch "$state_dir/usb-automount"
            if ! pgrep -u "$UID" -x udiskie >/dev/null; then launch udiskie --automount --no-tray --no-notify; fi
        else
            rm -f -- "$state_dir/usb-automount"
            pkill -u "$UID" -f '^(([^ ]*/)?python[0-9.]* )?([^ ]*/)?udiskie --automount --no-tray --no-notify$' || :
        fi
        ;;
    pointer/status) pointer_status ;;
    pointer/apply) set_pointer "$@" ;;
    power/status) battery_status ;;
    power/profile) set_profile "$1" ;;
    power/lock-idle)
        [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]] || die "Automatic screen lock is available in Hyprland."
        [[ ${1:-} =~ ^[0-9]{1,4}$ ]] && ((10#$1 <= 1440)) || die "Choose Never or enter 1 to 1440 minutes."
        mkdir -p -- "$state_dir"
        printf '%d\n' "$((10#$1))" | atomic_write "$state_dir/lock-idle-minutes"
        ;;
    power/idle)
        [[ $1 =~ ^[0-9]{1,5}$ ]] && ((10#$1 <= 65535)) || die "Invalid display idle timeout."
        mkdir -p -- "$state_dir"
        if [[ -z ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then xset +dpms; xset dpms 0 0 "$1"; fi
        printf '%d\n' "$((10#$1))" | atomic_write "$state_dir/display-idle"
        ;;
    clock/*|region/*|notifications/*) source "$root/settings/helpers/system-settings.sh" ;;
    brightness/status|brightness/set|night-light/status|night-light/set)
        exec "$root/scripts/hardware/$section.sh" "$action" "$@" ;;
    connections/*) source "$root/settings/helpers/connections.sh" ;;
    keyboard/list|keyboard/status|keyboard/apply)
        exec "$root/scripts/hardware/keyboard-layouts.sh" "$action" "$@" ;;
    shortcuts/list|shortcuts/apply) exec "$root/settings/helpers/shortcuts.sh" "$action" "$@" ;;
    displays/status|displays/preview) exec "$root/scripts/hardware/displays.sh" "--$action" "$@" ;;
    system/reload-dwm)
        [[ -z ${HYPRLAND_INSTANCE_SIGNATURE:-} && -n ${DISPLAY:-} ]] || die 'Open this action in AsterDesk DWM.'
        if [[ -x $HOME/.local/bin/asterdesk ]]; then exec "$HOME/.local/bin/asterdesk" --reload; fi
        command -v asterdesk >/dev/null || die 'Install AsterDesk before reloading DWM.'
        exec asterdesk --reload
        ;;
    system/reboot) exec systemctl reboot ;;
    *) die 'Unknown Settings action.' ;;
esac
