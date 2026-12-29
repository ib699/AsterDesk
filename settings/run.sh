#!/bin/sh
set -eu
settings=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)
page=connections
case "${1:-}" in
    --connections|--appearance|--displays|--night-light|--sound|--notifications|--clock|--region|--usb|--power|--pointer|--keyboard|--shortcuts) page=${1#--} ;;
    "") ;;
    *) printf 'Usage: %s [--connections|--appearance|--displays|--night-light|--sound|--notifications|--clock|--region|--usb|--power|--pointer|--keyboard|--shortcuts]\n' "$0" >&2; exit 2 ;;
esac
if ! command -v quickshell >/dev/null; then
    printf 'AsterDesk Settings requires Quickshell. Install the quickshell package.\n' >&2
    exit 1
fi
export ASTERDESK_SETTINGS_PAGE="$page"
if [ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && [ -n "${DISPLAY:-}" ]; then
    export QT_QPA_PLATFORM=xcb
fi
if quickshell ipc --path "$settings/qml" call settings open "$page" >/dev/null 2>&1; then exit 0; fi
exec quickshell --no-duplicate --path "$settings/qml"
