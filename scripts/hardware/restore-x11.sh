#!/usr/bin/env bash
# Apply saved X11 input and display-idle preferences at startup.
set -euo pipefail

source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/runtime.sh"

if [[ ${1:-} != --pointer-only ]] && seconds=$(read_idle_timeout 2>/dev/null); then
    xset dpms 0 0 "$seconds"
fi
command -v xinput >/dev/null || exit 0

speed=40 scroll='' tap=''
if [[ -r $state_dir/pointer.json ]]; then
    fields=$(awk -f "$json_reader" "$state_dir/pointer.json")
    while IFS=$'\t' read -r field value; do
        case $field in
            /speed)
                if [[ $value =~ ^-?(0|[1-9][0-9]{0,2})$ ]] && ((value>=-100 && value<=100)); then speed=$value; fi ;;
            /scroll) if [[ $value =~ ^[01]$ ]]; then scroll=$value; fi ;;
            /tap) if [[ $value =~ ^[01]$ ]]; then tap=$value; fi ;;
        esac
    done <<< "$fields"
fi
ratio=$(LC_ALL=C awk -v speed="$speed" 'BEGIN { printf "%.2f",speed/100 }')
devices=$(LC_ALL=C xinput list --short)
while IFS= read -r row; do
    [[ $row =~ id=([0-9]+)[[:space:]]+\[slave[[:space:]]+pointer ]] || continue
    device=${BASH_REMATCH[1]}
    props=$(LC_ALL=C xinput list-props "$device") || continue
    if [[ $props == *'libinput Accel Speed ('* ]]; then xinput set-prop "$device" 'libinput Accel Speed' "$ratio" || :; fi
    if [[ $props == *'libinput Tapping Enabled ('* ]]; then
        if [[ -n $tap ]]; then xinput set-prop "$device" 'libinput Tapping Enabled' "$tap" || :; fi
        if [[ -n $scroll && $props == *'libinput Natural Scrolling Enabled ('* ]]; then
            xinput set-prop "$device" 'libinput Natural Scrolling Enabled' "$scroll" || :
        fi
    fi
done <<< "$devices"
