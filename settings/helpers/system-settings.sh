# Native clock, locale, and notification settings. Sourced by settings.sh.

authorize() {
    local message result
    if message=$("$@" 2>&1); then return 0; fi
    case "$message" in
        *authentication*|*Authentication*|*denied*|*"Not authorized"*) ;;
        *) die "$message" ;;
    esac
    command -v alacritty >/dev/null && command -v pkexec >/dev/null || die "$message"
    result=$(mktemp -- "${XDG_RUNTIME_DIR:-/tmp}/asterdesk-auth.XXXXXX")
    alacritty -T "Authorize AsterDesk Settings" -e bash -c '
        pkexec "${@:2}"
        printf "%s\n" "$?" >"$1"
    ' asterdesk-auth "$result" "$@" >/dev/null 2>&1 || :
    local status
    status=$(<"$result")
    rm -f -- "$result"
    [[ $status == 0 ]] || die 'Authorization was cancelled or the system rejected the change.'
}

clock_status() {
    local keys key value zone='' automatic=no can_ntp=no sync=no
    keys=$(timedatectl show -p Timezone -p NTP -p CanNTP -p NTPSynchronized)
    while IFS='=' read -r key value; do
        case "$key" in
            Timezone) zone=$value ;;
            NTP) automatic=$value ;;
            CanNTP) can_ntp=$value ;;
            NTPSynchronized) sync=$value ;;
        esac
    done <<<"$keys"
    emit zone "$zone" automatic "$automatic" supportsAutomatic "$can_ntp" synced "$sync" \
        date "$(date +%F)" time "$(date +%H:%M)"
}

locale_name() {
    local language=${1%.utf8}
    if [[ $language != "$1" ]]; then printf '%s.UTF-8\n' "$language"; else printf '%s\n' "$1"; fi
}

region_status() {
    local language=C.UTF-8 formats='' key value
    if [[ -r /etc/locale.conf ]]; then
        while IFS='=' read -r key value; do
            value=${value//\"/}
            value=${value//\'/}
            case "$key" in
                LANG) language=$value ;;
                LC_TIME) formats=$value ;;
            esac
        done < /etc/locale.conf
    fi
    emit language "$(locale_name "$language")" formats "$(locale_name "$formats")"
}

locale_list() {
    locale -a | while IFS= read -r entry; do
        [[ $entry == C || $entry == *.utf8 || $entry == *.UTF-8 ]] && locale_name "$entry"
    done
    if [[ -r /usr/share/i18n/SUPPORTED ]]; then
        awk '$2 == "UTF-8" {
            sub(/\.UTF-8$/, "", $1)
            if ($1 ~ /^[A-Za-z0-9_]+$/) print $1 ".UTF-8"
        }' /usr/share/i18n/SUPPORTED
    fi
    printf '%s\n' C.UTF-8
}

ensure_locale() {
    local candidate=$1
    [[ $candidate == C || $candidate == C.UTF-8 || $candidate =~ ^[A-Za-z0-9_]+\.UTF-8$ ]] || die 'Invalid locale.'
    if locale -a | awk -v name="$candidate" '
        BEGIN { sub(/\.UTF-8$/, ".utf8", name) }
        $0 == name { found = 1 }
        END { exit !found }
    '; then return; fi
    [[ -r /usr/share/i18n/SUPPORTED ]] && awk -v name="$candidate" '
        $2 == "UTF-8" {
            sub(/\.UTF-8$/, "", $1)
            if ($1 ".UTF-8" == name) found = 1
        }
        END { exit !found }
    ' /usr/share/i18n/SUPPORTED || die "Locale $candidate is unavailable."
    authorize /usr/bin/localedef --no-archive -i "${candidate%.UTF-8}" -f UTF-8 "$candidate"
}

set_region() {
    local language=$1 formats=$2 flag
    ensure_locale "$language"
    local settings=()
    if [[ -n $formats ]]; then ensure_locale "$formats"; fi
    for flag in LC_TIME LC_NUMERIC LC_MONETARY LC_PAPER LC_MEASUREMENT; do
        settings+=("$flag=$formats")
    done
    authorize /usr/bin/localectl set-locale "LANG=$language" "${settings[@]}"
}

case "$section/$action" in
    clock/status) clock_status ;;
    clock/zones) exec timedatectl list-timezones ;;
    clock/zone)
        zone=${1:-}
        [[ $zone =~ ^[A-Za-z0-9_+-]+(/[A-Za-z0-9_+-]+)*$ && -f /usr/share/zoneinfo/$zone ]] || die 'Choose a valid time zone.'
        authorize /usr/bin/timedatectl set-timezone "$zone"
        ;;
    clock/automatic)
        [[ ${1:-} == yes || ${1:-} == no ]] || die 'Choose whether to synchronize the clock.'
        authorize /usr/bin/timedatectl set-ntp "$1"
        ;;
    clock/time)
        [[ ${1:-} =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ && ${2:-} =~ ^([01][0-9]|2[0-3]):[0-5][0-9]$ ]] ||
            die 'Enter a date and time in YYYY-MM-DD and HH:MM format.'
        date -d "$1 $2" +%s >/dev/null || die 'Enter a valid date and time.'
        authorize /usr/bin/timedatectl set-time "$1 $2:00"
        ;;
    region/status) region_status ;;
    region/locales) locale_list | sort -u ;;
    region/apply) set_region "${1:?Choose a language.}" "${2:-}" ;;
    notifications/*)
        [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]] || die 'These controls are available in the AsterDesk Hyprland session.'
        LC_ALL=C.UTF-8 exec quickshell ipc --path "$root/hyprland/quickshell" call notifications "$action" "$@"
        ;;
    *) die 'Unknown system settings action.' ;;
esac
