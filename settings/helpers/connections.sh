# Sourced by settings.sh. Use the same radio commands as Quick Settings.
radio="$root/scripts/hardware/radios"
nm_values() { nmcli --escape no --get-values "$@" 2>/dev/null || :; }
uuid_re='^[0-9a-fA-F-]{36}$'
dev_re='^[[:alnum:]_.-]+$'
bt_re='^([[:xdigit:]]{2}:){5}[[:xdigit:]]{2}$'

list_profiles() {
    local uuid type device name ssid active profiles
    active=$(nmcli -t -f UUID,TYPE,DEVICE connection show --active)
    profiles=$(nmcli -t -f UUID,TYPE connection show)
    local -A devices=()
    while IFS=: read -r uuid type device; do
        if [[ $uuid =~ $uuid_re && $device =~ $dev_re && $device != -- ]]; then devices[$uuid]=$device; fi
    done <<< "$active"
    while IFS=: read -r uuid type; do
        [[ $uuid =~ $uuid_re ]] || continue
        device=${devices[$uuid]:-}
        case $type in
            802-11-wireless|wifi)
                name=$(nm_values connection.id connection show uuid "$uuid")
                ssid=$(nm_values 802-11-wireless.ssid connection show uuid "$uuid")
                emit kind profile id "$uuid" name "$name" ssid "$ssid" device "$device"
                ;;
            802-3-ethernet|ethernet)
                [[ -n $device ]] || continue
                name=$(nm_values connection.id connection show uuid "$uuid")
                emit kind ethernet id "$uuid" name "$name" device "$device"
                ;;
        esac
    done <<< "$profiles"
}

ipv4_subnets() {
    awk -v kind="$1" -F '[./]' '
        NF == 5 && $5 ~ /^[0-9]+$/ && $5 <= 32 {
            subnet=""; mask=""
            for (i=1; i<=4; i++) {
                if ($i !~ /^[0-9]+$/ || $i > 255) next
                bits=$5-(i-1)*8
                step=bits<=0 ? 256 : bits>=8 ? 1 : 2^(8-bits)
                subnet=subnet (i>1 ? "." : "") int($i/step)*step
                mask=mask (i>1 ? "." : "") 256-step
            }
            value=kind=="subnet" ? subnet "/" $5 : mask
            if (!seen[value]++) print value
        }
    '
}

network_details() {
    local device=$1 output line field value separator
    local -A data=()
    [[ $device =~ $dev_re ]] || die 'Unknown network adapter.'
    output=$(nmcli -t --escape no -f GENERAL.DEVICE,GENERAL.HWADDR,GENERAL.MTU,IP4.ADDRESS,IP4.GATEWAY,IP4.DNS,IP6.ADDRESS,IP6.GATEWAY,IP6.DNS device show "$device")
    while IFS= read -r line; do
        [[ $line == *:* ]] || continue
        field=${line%%:*} value=${line#*:}
        [[ -n $value && $value != -- ]] || continue
        field=${field%%\[*}
        separator=''
        if [[ -v data[$field] ]]; then separator=$'\n'; fi
        data[$field]=${data[$field]:-}$separator$value
    done <<< "$output"

    local ipv4=${data[IP4.ADDRESS]:-}
    emit interface "$device" mac "${data[GENERAL.HWADDR]:-}" mtu "${data[GENERAL.MTU]:-}" \
        ipv4 "$ipv4" subnet "$(ipv4_subnets subnet <<< "$ipv4")" subnetMask "$(ipv4_subnets mask <<< "$ipv4")" \
        gateway4 "${data[IP4.GATEWAY]:-}" dns4 "${data[IP4.DNS]:-}" \
        ipv6 "${data[IP6.ADDRESS]:-}" gateway6 "${data[IP6.GATEWAY]:-}" dns6 "${data[IP6.DNS]:-}"
}

case $action in
    wifi|bluetooth)
        method=${1:?}
        shift
        case $method in list|status|connect|disconnect|scan|toggle-power) ;; *) die "Unknown radio action.";; esac
        exec "$radio/$action" --settings "$method" "$@"
        ;;
    profiles) list_profiles ;;
    activate)
        [[ $1 =~ $uuid_re && $(nm_values connection.type connection show uuid "$1") == 802-11-wireless ]] ||
            die "That saved Wi-Fi profile is no longer available."
        nmcli --wait 20 connection up uuid "$1" >&2
        ;;
    forget)
        [[ $1 =~ $uuid_re && $(nm_values connection.type connection show uuid "$1") == 802-11-wireless ]] ||
            die "That saved Wi-Fi profile is no longer available."
        nmcli connection delete uuid "$1" >&2
        ;;
    network-details) network_details "$1" ;;
    bluetooth-details)
        [[ $1 =~ $bt_re ]] || die 'Unknown Bluetooth device.'
        info=$(bluetoothctl --timeout 4 info "$1")
        emit trusted "$(sed -n 's/^[[:space:]]*Trusted: //p' <<< "$info")" \
            battery "$(sed -nE 's/^[[:space:]]*Battery Percentage: .*\(([0-9]+)\).*$/\1/p' <<< "$info")" \
            type "$(sed -n 's/^[[:space:]]*Icon: //p' <<< "$info")"
        ;;
    unpair)
        [[ $1 =~ $bt_re ]] || die 'Unknown Bluetooth device.'
        reply=$(bluetoothctl --timeout 10 remove "$1" 2>&1) || die "$reply"
        [[ $reply == *'Device has been removed'* || $reply == *'Device removed'* ]] || die "$reply"
        ;;
    network-manager) launch nm-connection-editor ;;
    bluetooth-manager) launch blueman-manager ;;
    *) die 'Unknown connection command.' ;;
esac
