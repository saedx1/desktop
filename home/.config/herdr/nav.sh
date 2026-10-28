#!/bin/sh
dir=$1
key=$2
info=$(herdr pane process-info --current) || exit 0
pane=$(printf '%s' "$info" | jq -r '.result.process_info.pane_id')
if printf '%s' "$info" | jq -e '.result.process_info.foreground_processes[] | select(.name | test("^n?vim$"))' >/dev/null; then
  herdr pane send-keys "$pane" "$key" >/dev/null
else
  herdr pane focus --pane "$pane" --direction "$dir" >/dev/null
fi
