#!/bin/sh
# Runs mons against a stubbed xrandr and checks the layout it applies.
set -u

repo=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0

printf '#!/bin/sh\n[ "$1" = --query ] && cat %s/query || echo "$*" >> %s/calls\n' "$tmp" "$tmp" > "$tmp/xrandr"
chmod +x "$tmp/xrandr"
printf '#!/bin/sh\n' > "$tmp/xsetroot"; chmod +x "$tmp/xsetroot"
PATH=$tmp:$PATH
export HOME=$tmp

check() {
	if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: got '$2' want '$3'"; fail=1; fi
}
run() { printf '%s\n' "$@" > "$tmp/query"; : > "$tmp/calls"; sh "$repo/home/.local/bin/mons"; cat "$tmp/calls"; }

check "laptop only" "$(run 'eDP-1 connected primary 1920x1200+0+0' 'DP-3-1 disconnected')" \
	"--output eDP-1 --auto --primary"

check "unplug turns off stale output" "$(run 'eDP-1 connected' 'DP-3-1 disconnected 1920x1080+0+0')" \
	"--output eDP-1 --auto --primary --output DP-3-1 --off"

check "unknown externals chain right, laptop off" "$(run 'eDP-1 connected' 'DP-3-1 connected' 'DP-3-3 connected')" \
	"--output eDP-1 --off --output DP-3-1 --auto --primary --output DP-3-3 --auto --right-of DP-3-1"

mkdir "$tmp/.screenlayout"
echo 'xrandr saved' > "$tmp/.screenlayout/DP-3-1+DP-3-3.sh"
check "saved layout wins" "$(run 'eDP-1 connected 1920x1200+0+0' 'DP-3-1 connected' 'DP-3-3 connected')" "saved"

exit $fail
