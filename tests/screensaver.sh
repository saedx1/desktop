#!/bin/sh
# Runs screensaver against stubbed X tools and checks when it shows the video and when it locks.
set -u

repo=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0

stub() { printf '#!/bin/sh\n%s\n' "$2" > "$tmp/$1"; chmod +x "$tmp/$1"; }
stub xset '[ "$1" = q ] && echo "  timeout:  600    cycle:  0"; [ "$1" = s ] && echo "xset $*" >> '"$tmp"'/log; true'
stub xdotool 'echo "$*" >> '"$tmp"'/log'
stub lock_screen 'echo lock >> '"$tmp"'/log'
stub pgrep 'cat '"$tmp"'/procs'
# Prints the idle times listed in $tmp/idle one per call, repeating the last.
stub xprintidle 'n=$(cat '"$tmp"'/n 2>/dev/null || echo 1); sed -n "${n}p" '"$tmp"'/idle | grep . || tail -n 1 '"$tmp"'/idle; echo $((n + 1)) > '"$tmp"'/n'
stub sleep 'true'
PATH=$tmp:$PATH

check() {
	if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: got '$2' want '$3'"; fail=1; fi
}
run() {
	printf '%s\n' "$1" > "$tmp/procs"; shift
	printf '%s\n' "$@" > "$tmp/idle"; rm -f "$tmp/n"; : > "$tmp/log"
	sh "$repo/home/.local/bin/screensaver"; tr '\n' ';' < "$tmp/log"
}
wall='1 mpv --wid=0x3600001 --loop-playlist=inf video'

check "idle shows video until input, then locks" "$(run "$wall" 600000 0 200 400 100)" \
	"windowraise 0x3600001;windowfocus 0x3600001;xset s reset;lock;windowlower 0x3600001;"
check "suspend while active locks straight away" "$(run "$wall" 3000)" "lock;windowlower 0x3600001;"
check "no wallpaper just locks" "$(run '' 600000)" "lock;"

exit $fail
