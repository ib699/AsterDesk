#!/bin/sh

root=$(CDPATH= cd -- "$(dirname -- "$(readlink -f -- "$0")")/../.." && pwd) || exit 1
exec "$root/scripts/hardware/keyboard-layouts.sh" next
