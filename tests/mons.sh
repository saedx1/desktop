#!/bin/sh
# Runs mons against a stubbed xrandr and checks the layout it applies.
set -u

repo=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0

printf '#!/bin/sh\n[ "$1" = --query ] && exec cat %s/query\necho "$*" >> %s/calls\n[ "$*" != "$XFAIL" ]\n' "$tmp" "$tmp" > "$tmp/xrandr"
chmod +x "$tmp/xrandr"
for s in xsetroot pkill; do printf '#!/bin/sh\n' > "$tmp/$s"; chmod +x "$tmp/$s"; done
printf '#!/bin/sh\nexit 1\n' > "$tmp/pgrep"; chmod +x "$tmp/pgrep"
PATH=$tmp:$PATH
export HOME=$tmp WALLPAPER_VIDEO=none

check() {
	if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: got '$2' want '$3'"; fail=1; fi
}
run() { printf '%s\n' "$@" > "$tmp/query"; : > "$tmp/calls"; sh "$repo/home/.local/bin/mons"; cat "$tmp/calls"; }

check "laptop already alone is left on" "$(run 'eDP-1 connected primary 1920x1200+0+0' 'DP-3-1 disconnected')" \
	"--output eDP-1 --auto --primary"

check "unplug frees stale output then restarts panel" "$(run 'eDP-1 connected' 'DP-3-1 disconnected 1920x1080+0+0')" \
	"--output DP-3-1 --off
--output eDP-1 --off
--output eDP-1 --auto --primary"

check "panel that is off is restarted" "$(run 'eDP-1 connected primary (normal left)')" \
	"--output eDP-1 --off
--output eDP-1 --auto --primary"

check "stale output with panel on still restarts panel" \
	"$(run 'eDP-1 connected 1920x1200+0+0' 'DP-3-1 disconnected 1920x1080+1920+0' 'DP-3-3 disconnected 1920x1080+0+0')" \
	"--output DP-3-1 --off --output DP-3-3 --off
--output eDP-1 --off
--output eDP-1 --auto --primary"

check "no laptop panel only frees stale output" "$(run 'DP-1 disconnected 1920x1080+0+0')" "--output DP-1 --off"

check "panel comes back when freeing stale output fails" "$(export XFAIL='--output DP-3-1 --off'; run 'eDP-1 connected' 'DP-3-1 disconnected 1920x1080+0+0')" \
	"--output DP-3-1 --off
--output eDP-1 --off
--output eDP-1 --auto --primary"
check "unknown externals chain right, laptop off" "$(run 'eDP-1 connected' 'DP-3-1 connected' 'DP-3-3 connected')" \
	"--output eDP-1 --off --output DP-3-1 --auto --primary --output DP-3-3 --auto --right-of DP-3-1"

mkdir "$tmp/.screenlayout"
echo 'xrandr saved' > "$tmp/.screenlayout/DP-3-1+DP-3-3.sh"
echo 'exit 1' > "$tmp/.screenlayout/DP-1.sh"
check "failing saved layout falls back to the panel" "$(run 'eDP-1 connected' 'DP-1 connected')" "--output eDP-1 --auto --primary"

check "saved layout wins" "$(run 'eDP-1 connected 1920x1200+0+0' 'DP-3-1 connected' 'DP-3-3 connected')" "saved"

exit $fail
