# Shared Bash helpers for desktop commands.
state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/AsterDesk"
runtime_dir="${XDG_RUNTIME_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/AsterDesk}"
json_reader="$(dirname -- "${BASH_SOURCE[0]}")/json.awk"

json_string() {
    local LC_ALL=C value=$1 char escape i
    value=${value//\\/\\\\}
    value=${value//\"/\\\"}
    for ((i=1; i<32; i++)); do
        printf -v escape '%02x' "$i"
        printf -v char '%b' "\\x$escape"
        if [[ $value == *"$char"* ]]; then
            value=${value//"$char"/\\u00$escape}
        fi
    done
    printf '"%s"' "$value"
}

atomic_write() {
    local file=$1 temporary
    temporary=$(mktemp -- "$file.XXXXXX") || return
    if ! cat >"$temporary" || ! mv -fT -- "$temporary" "$file"; then
        rm -f -- "$temporary"
        return 1
    fi
}

read_idle_timeout() {
    local seconds
    [[ -r $state_dir/display-idle ]] || return 1
    { IFS= read -r seconds || [[ -n $seconds ]]; } < "$state_dir/display-idle" || return 1
    [[ $seconds =~ ^[0-9]{1,5}$ ]] && ((10#$seconds <= 65535)) || return 1
    printf '%d\n' "$((10#$seconds))"
}
