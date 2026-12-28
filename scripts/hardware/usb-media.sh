#!/usr/bin/env bash
# Mount removable filesystems through UDisks and expose one at ~/media.
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)
source "$root/scripts/lib/runtime.sh"
target="$HOME/media"
private_root="/run/media/$(id -un)"
declare -a devices=() available=() mounted=()
declare -A parent=() transport=() kind=() fstype=() uuid=() serial=() label=() size=() points=() location=()

fail() { printf '%s\n' "$*" >&2; exit 1; }

snapshot() {
    local rows row key value device ancestor point
    local -a paths=()
    local -A fields=()
    devices=() available=() mounted=() location=()
    parent=() transport=() kind=() fstype=() uuid=() serial=() label=() size=() points=()
    rows=$(lsblk -P -p -o PATH,PKNAME,TYPE,TRAN,FSTYPE,UUID,MAJ:MIN,LABEL,SIZE,MOUNTPOINTS)
    local pair='^([^=[:space:]]+)="([^"]*)"[[:space:]]*'
    while IFS= read -r row; do
        fields=()
        while [[ $row =~ $pair ]]; do
            key=${BASH_REMATCH[1]} value=${BASH_REMATCH[2]}
            row=${row#"${BASH_REMATCH[0]}"}
            printf -v 'fields[$key]' '%b' "$value"
        done
        device=${fields[PATH]:-}
        [[ $device == /dev/* ]] || continue
        paths+=("$device")
        parent[$device]=${fields[PKNAME]:-}
        transport[$device]=${fields[TRAN]:-}
        kind[$device]=${fields[TYPE]:-}
        fstype[$device]=${fields[FSTYPE]:-}
        uuid[$device]=${fields[UUID]:-}
        serial[$device]=${fields[MAJ:MIN]:-}
        label[$device]=${fields[LABEL]:-}
        size[$device]=${fields[SIZE]:-}
        points[$device]=${fields[MOUNTPOINTS]:-}
    done <<< "$rows"
    linked=''
    target_path=$(readlink -m -- "$target")
    for device in "${paths[@]}"; do
        case ${kind[$device]} in disk|part) ;; *) continue ;; esac
        case ${fstype[$device]} in vfat|exfat|ntfs|ext[234]|btrfs|f2fs|xfs|udf|iso9660) ;; *) continue ;; esac
        ancestor=$device
        while [[ -n $ancestor && ${transport[$ancestor]:-} != usb ]]; do
            ancestor=${parent[$ancestor]:-}
        done
        [[ -n $ancestor ]] || continue
        devices+=("$device")
        if [[ -z ${points[$device]} ]]; then available+=("$device"); continue; fi
        while IFS= read -r point; do
            [[ -n $point ]] || continue
            if [[ $point == "$target_path" ]] && { [[ ! -L $target ]] || media_link; }; then
                linked=$device
                location[$device]=$target
                break
            fi
            if [[ ${point%/*} == "$private_root" ]]; then location[$device]=$point; fi
        done <<< "${points[$device]}"
        if [[ -v location[$device] ]]; then mounted+=("$device"); fi
    done
}

media_link() { [[ -L $target && ${target_path%/*} == "$private_root" ]]; }
occupied() {
    if [[ -L $target ]]; then
        ! media_link || mountpoint -q -- "$target_path"
    elif [[ -e $target ]]; then
        [[ ! -d $target ]] || mountpoint -q -- "$target" || [[ -n $(find "$target" -mindepth 1 -maxdepth 1 -print -quit) ]]
    else
        return 1
    fi
}

encode_drive() {
    local device=$1
    printf '{"path":%s,"fstype":%s,"size":%s,"label":%s,"location":%s}' \
        "$(json_string "$device")" "$(json_string "${fstype[$device]}")" "$(json_string "${size[$device]}")" \
        "$(json_string "${label[$device]}")" "$(json_string "${location[$device]:-}")"
}

encode_drives() {
    local device sep=''
    printf '['
    for device; do
        printf '%s' "$sep"; encode_drive "$device"; sep=,
    done
    printf ']'
}

pick() {
    local prompt=$1
    shift
    local -a choices=("$@") names=()
    local device name index
    chosen=''
    if [[ -n $requested ]]; then
        for device; do if [[ $device == "$requested" ]]; then chosen=$device; return; fi; done
        fail "That USB filesystem is no longer available."
    fi
    if ((${#choices[@]}==1)); then chosen=${choices[0]}; return; fi
    for device; do
        name=${label[$device]//$'\n'/ }
        names+=("$device · ${size[$device]} · ${fstype[$device]}${name:+ · $name}")
    done
    if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
        index=$(printf '%s\n' "${names[@]}" | fuzzel --dmenu --index --prompt "$prompt › ") || return 0
    else
        index=$(printf '%s\n' "${names[@]}" | rofi -dmenu -i -no-custom -format i -p "$prompt") || return 0
    fi
    if [[ $index =~ ^[0-9]{1,6}$ ]] && ((10#$index < ${#choices[@]})); then chosen=${choices[10#$index]}; fi
}

udisks() {
    local action=$1 device=$2
    local -a options=()
    if [[ $action == mount ]]; then options=(--options nosuid,nodev,noexec); fi
    udisksctl "$action" --block-device "$device" --no-user-interaction "${options[@]}" >/dev/null
}

mount_usb() {
    local source_uid source_serial source_type point device
    if occupied; then fail "$target must be empty before mounting a USB drive."; fi
    ((${#available[@]})) || fail "No unmounted USB filesystem found."
    pick 'Mount USB' "${available[@]}"
    [[ -n $chosen ]] || return 0
    device=$chosen source_serial=${serial[$chosen]} source_uid=${uuid[$chosen]} source_type=${fstype[$chosen]}
    snapshot
    [[ -z ${points[$device]:-} && ${serial[$device]:-} == "$source_serial" && ${uuid[$device]:-} == "$source_uid" &&
       ${fstype[$device]:-} == "$source_type" && " ${available[*]} " == *" $device "* ]] ||
        fail "The selected USB device changed while it was being selected."
    udisks mount "$device"
    snapshot
    point=${location[$device]:-}
    if [[ ${point%/*} != "$private_root" ]] || occupied ||
        ! { if [[ -L $target ]]; then unlink -- "$target"; elif [[ -d $target ]]; then rmdir -- "$target"; else true; fi; } ||
        ! ln -sT -- "$point" "$target"; then
        udisks unmount "$device" || :
        fail "Could not link the private USB mount at $target."
    fi
    printf 'USB mounted at %s.\n' "$target"
}

unmount_usb() {
    local selected_location selected_serial
    ((${#mounted[@]})) || fail "No USB filesystem is mounted in your session."
    if [[ -z $requested && -n $linked ]]; then
        chosen=$linked
    else
        pick 'Unmount USB' "${mounted[@]}"
    fi
    [[ -n $chosen ]] || return 0
    selected_location=${location[$chosen]} selected_serial=${serial[$chosen]}
    snapshot
    [[ ${location[$chosen]:-} == "$selected_location" && ${serial[$chosen]:-} == "$selected_serial" ]] ||
        fail "The selected USB filesystem changed while it was being selected."
    udisks unmount "$chosen"
    if [[ $chosen == "$linked" && -L $target && $(readlink -m -- "$target") == "$target_path" ]]; then
        unlink -- "$target"
        mkdir -m 700 -- "$target"
    fi
    printf 'USB unmounted. You can unplug it.\n'
}

action=${1:-} requested=''
if [[ $# == 3 && $2 == --device && ( $action == mount || $action == unmount ) ]]; then requested=$3
elif [[ $# != 1 ]]; then fail "Usage: $0 mount|unmount|status|list [--device PATH]"; fi

case $action in
    status) snapshot; ((${#mounted[@]})); exit ;;
    list)
        snapshot
        busy=false
        if occupied; then busy=true; fi
        printf '{"target":%s,"occupied":%s,"mounted_drives":' "$(json_string "$target")" "$busy"
        encode_drives "${mounted[@]}"
        printf ',"available":'
        encode_drives "${available[@]}"
        printf '}\n'
        exit ;;
    mount|unmount) ;;
    *) fail "Usage: $0 mount|unmount|status|list [--device PATH]" ;;
esac
((EUID!=0)) || fail "Run this script as your regular desktop user."
mkdir -p -m 700 -- "$runtime_dir"
exec 9>"$runtime_dir/asterdesk-usb.lock"
flock -n 9 || fail "Another USB mount or unmount is in progress."
snapshot
"${action}_usb"
if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
    quickshell ipc --path "$root/hyprland/quickshell" call desktop refreshUsb >/dev/null 2>&1 || :
fi
