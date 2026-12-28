#!/bin/sh
set -eu
project=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd -P)
exec "$project/dwm/start.sh" "$@"
