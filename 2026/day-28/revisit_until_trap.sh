#!/bin/bash
# Day 28 revisit: an until loop, and trap so cleanup runs on every exit
set -euo pipefail

TMP_FILE=$(mktemp)

cleanup() {
    rm -f "$TMP_FILE"
    echo "cleanup: removed $TMP_FILE"
}
trap cleanup EXIT
trap 'echo; echo "Ctrl+C pressed, stopping early"; exit 130' INT

read -r -p "Your name: " name
read -r -p "Count down from: " start

if ! [[ "$start" =~ ^[0-9]+$ ]]; then
    echo "Error: '$start' is not a number"
    exit 1
fi

echo "Hi $name, counting down from $start" > "$TMP_FILE"
cat "$TMP_FILE"

n=$start
until [ "$n" -lt 0 ]; do
    echo "$n"
    n=$((n - 1))
    sleep 1
done

echo "finished, temp file still there: $(ls "$TMP_FILE")"
