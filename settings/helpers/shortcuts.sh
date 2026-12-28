#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
root=$(cd -- "$(dirname -- "$0")/../.." && pwd -P)
source "$root/scripts/lib/runtime.sh"
command=${1:?}
is_hypr=false
header="$root/dwm/config.def.h"
override="$state_dir/hyprland/bindings.tsv"
defaults="$root/hyprland/bindings.tsv"
if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then is_hypr=true; header=$override; fi
fail() { printf '%s\n' "$*" >&2; exit 1; }
fingerprint() {
    if [[ -f $header ]]; then sha256sum < "$header" | cut -d' ' -f1
    else printf '%s\n' missing; fi
}
if [[ $command == list ]]; then
    fingerprint
    if $is_hypr; then
        awk -F'\t' -v src="$override" 'BEGIN {
            OFS = FS
            while ((getline < src) > 0) keys[$1]=$2
            close(src)
        }
        NF==4 { if ($1 in keys) $2=keys[$1]; print }' "$defaults"
    else
        cat -- "$header"
    fi
    exit
fi
[[ $command == apply ]] || fail 'Unknown shortcut command.'
mkdir -p -- "$runtime_dir"
exec 9>"$runtime_dir/asterdesk-shortcuts.lock"
flock -n 9 || fail 'Another shortcut update is in progress.'
expected=${2:?}
[[ $(fingerprint) == "$expected" ]] || fail 'The bindings changed on disk. Reload the page before editing.'
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
if [[ -f $header ]]; then cp -- "$header" "$work/original"; fi
# Stop at an explicit line terminator. Closing the window then aborts instead of saving.
printf '{"ready":true}\n'
awk '/^__ASTERDESK_END__$/ { complete=1; exit } { print } END { exit !complete }' > "$work/updated"
[[ -s $work/updated ]] || fail 'The new binding file is empty.'
if $is_hypr; then
    # Merge changed entries into the existing map and retain any untouched overrides.
    existing=/dev/null
    if [[ -r $header ]]; then existing=$header; fi
    awk -F'\t' '
        FILENAME==ARGV[1] { valid[$1]=1; next }
        NF!=2 || !($1 in valid) || $2 !~ /^((ALT|CTRL|SHIFT|SUPER) \+ )*[a-zA-Z0-9_]+$/ { exit 1 }
        { fields[$1]=$2 }
        END { for (id in fields) print id "\t" fields[id] }
    ' "$defaults" "$existing" "$work/updated" > "$work/merged" ||
        fail 'The binding file contains an unsupported shortcut.'
    mkdir -p -- "${header%/*}"
    atomic_write "$header" < "$work/merged"
    if ! reload=$(hyprctl reload config-only) || [[ $reload != ok ]] || [[ -n $(hyprctl configerrors) ]]; then
        if [[ -f $work/original ]]; then atomic_write "$header" < "$work/original"; else rm -f -- "$header"; fi
        hyprctl reload config-only >/dev/null || :
        fail 'Hyprland rejected the shortcuts. The previous bindings were restored.'
    fi
    exit
fi

source_dir=${header%/*}
build="$work/dwm"
mkdir "$build"
cp -r -- "$source_dir"/{Makefile,config.mk,config.def.h,drw.c,drw.h,dwm.c,functions.h,layouts,themes,util.c,util.h} "$build/"
cp -- "$work/updated" "$build/config.def.h"
if ! make -C "$build" all > "$work/build.log" 2>&1; then
    cat "$work/build.log" >&2
    exit 1
fi
destination="$HOME/.local/bin/asterdesk"
if [[ ! -x $destination ]]; then destination=$(command -v asterdesk || :); fi
[[ -n $destination ]] || fail 'Install AsterDesk before rebuilding keyboard shortcuts.'
destination=$(realpath -- "$destination")
[[ $(fingerprint) == "$expected" ]] || fail 'The bindings changed during the build.'
generated="$source_dir/config.h"
refresh=false
if [[ -f $generated ]] && cmp -s -- "$generated" "$header"; then refresh=true; fi
rollback() {
    atomic_write "$header" < "$work/original"
    if $refresh; then atomic_write "$generated" < "$work/original"; fi
}
atomic_write "$header" < "$work/updated"
if $refresh && ! atomic_write "$generated" < "$work/updated"; then rollback; fail 'Could not update the generated header.'; fi
if [[ -w ${destination%/*} ]]; then
    pending=$(mktemp "${destination%/*}/.asterdesk.XXXXXX")
    if ! install -m755 -- "$build/dwm" "$pending" || ! mv -fT -- "$pending" "$destination"; then
        rm -f -- "$pending"; rollback; fail 'Could not install the new AsterDesk binary.'
    fi
elif ! alacritty -T "Install AsterDesk" -e sudo -- install -m755 -- "$build/dwm" "$destination" ||
        ! cmp -s -- "$build/dwm" "$destination"; then
    rollback; fail 'The AsterDesk installation was not authorized.'
fi
