# Sourced by settings.sh. Use the same radio commands as Quick Settings.
radio="$root/scripts/hardware/radios"
nm_values() { nmcli --escape no --get-values "$@" 2>/dev/null || :; }
uuid_re='^[0-9a-fA-F-]{36}$'
dev_re='^[[:alnum:]_.-]+$'
bt_re='^([[:xdigit:]]{2}:){5}[[:xdigit:]]{2}$'

list_profiles() {
    local uuid type device name ssid wanted state gateway address dns source
    local -A devices=()
    while IFS=: read -r uuid type device; do
        if [[ $uuid =~ $uuid_re && $device =~ $dev_re && $device != -- ]]; then devices[$uuid]=$device; fi
    done < <(nmcli -t -f UUID,TYPE,DEVICE connection show --active 2>/dev/null || :)
    while IFS=: read -r uuid type; do
        [[ $uuid =~ $uuid_re ]] || continue
        device=${devices[$uuid]:-}
        name=$(nm_values connection.id connection show uuid "$uuid")
        case $type in
            802-11-wireless|wifi)
                ssid=$(nm_values 802-11-wireless.ssid connection show uuid "$uuid")
                emit kind profile id "$uuid" name "$name" ssid "$ssid" device "$device"
                ;;
            802-3-ethernet|ethernet)
                [[ -n $device ]] || continue
                address=$(nm_values IP4.ADDRESS,IP6.ADDRESS device show "$device")
                gateway=$(nm_values IP4.GATEWAY,IP6.GATEWAY device show "$device")
                dns=$(nm_values IP4.DNS,IP6.DNS device show "$device")
                emit kind ethernet id "$uuid" name "$name" device "$device" address "$address" gateway "$gateway" dns "$dns"
                ;;
        esac
    done < <(nmcli -t -f UUID,TYPE connection show 2>/dev/null || :)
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
    wifi-details)
        [[ $1 =~ $dev_re ]] || die 'Unknown adapter.'
        emit address "$(nm_values IP4.ADDRESS,IP6.ADDRESS device show "$1")" \
            gateway "$(nm_values IP4.GATEWAY,IP6.GATEWAY device show "$1")" \
            dns "$(nm_values IP4.DNS,IP6.DNS device show "$1")"
        ;;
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
