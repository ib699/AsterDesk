#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)
source "$root/scripts/lib/runtime.sh"
snapshot="$state_dir/airplane-radios"

radios() {
    rfkill -n -r -o ID,TYPE,DEVICE,SOFT |
        awk '$1 ~ /^[0-9]+$/ && ($2 == "wlan" || $2 == "bluetooth" || $2 == "wwan")'
}

case "${1:-}" in
    status)
        available=false enabled=false
        if rows=$(radios 2>/dev/null) && [[ -n $rows ]]; then available=true; fi
        if [[ -f $snapshot ]]; then enabled=true; fi
        printf '{"available":%s,"enabled":%s}\n' "$available" "$enabled"
        ;;
    toggle)
        mkdir -p -- "$state_dir"
        exec 9>"$state_dir/airplane.lock"
        flock 9
        rows=$(radios)
        [[ -n $rows ]] || { printf '%s\n' 'No wireless adapters could be found.' >&2; exit 1; }
        if [[ -f $snapshot ]]; then
            while read -r id type name soft; do
                if [[ $soft == blocked ]] && grep -Fxq -- "$type $name" "$snapshot"; then
                    rfkill unblock "$id"
                fi
            done <<<"$rows"
            rm -f -- "$snapshot"
        else
            changed=()
            saved=()
            while read -r id type name soft; do
                [[ $soft == unblocked ]] || continue
                if ! rfkill block "$id"; then
                    for id in "${changed[@]}"; do rfkill unblock "$id" || :; done
                    exit 1
                fi
                changed+=("$id")
                saved+=("$type $name")
            done <<<"$rows"
            if ! printf '%s\n' "${saved[@]}" | atomic_write "$snapshot"; then
                for id in "${changed[@]}"; do rfkill unblock "$id" || :; done
                exit 1
            fi
        fi
        ;;
    *) exit 2 ;;
esac
