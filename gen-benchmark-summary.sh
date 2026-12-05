#!/bin/sh
set -eu

if [ "$#" -gt 1 ]; then
    printf 'usage: %s [database]\n' "$0" >&2
    exit 2
fi

exec sqlite3 -header -csv "${1:-orbm.sqlite}" 'SELECT * FROM benchmark_summary ORDER BY model_id;'