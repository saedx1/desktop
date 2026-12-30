#!/bin/sh
# Runs lock_screen against a stubbed slock and fake status bar scripts.
set -u

repo=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0

export XDG_CONFIG_HOME=$tmp/cfg TMPDIR=$tmp LOCK_REFRESH=1
cfg=$XDG_CONFIG_HOME
mkdir -p "$cfg/statusbar/scripts" "$cfg/statusbar-local/scripts" "$cfg/lockscreen" "$tmp/bin"

stub() { printf '#!/bin/sh\n%s\n' "$2" > "$1"; chmod +x "$1"; }
stub "$tmp/bin/slock" 'echo "$*" > '"$tmp"'/args
echo "$SLOCK_INFO" > '"$tmp"'/path
stat -c %a "$SLOCK_INFO" > '"$tmp"'/mode
cat "$SLOCK_INFO" > '"$tmp"'/first
sleep "${SLOCK_WAIT:-0}"
cat "$SLOCK_INFO" > '"$tmp"'/last
echo "${SLOCK_TRANSPARENT:-}" > '"$tmp"'/transparent
exit "${SLOCK_RC:-0}"'
# The video wallpaper and picom only "run" while $tmp/procs exists.
stub "$tmp/bin/pgrep" 'case "$1" in
-af) cat '"$tmp"'/procs 2>/dev/null ;;
-x) [ -f '"$tmp"'/procs ] ;;
*) exec /usr/bin/pgrep "$@" ;;
esac'
stub "$tmp/bin/xdotool" '[ "$1" = search ] || echo "$*" >> '"$tmp"'/x'
stub "$tmp/bin/dunstctl" '[ "$1" = is-paused ] && echo false || echo "dunst $*" >> '"$tmp"'/x'
PATH=$tmp/bin:$PATH

check() {
	if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: got '$2' want '$3'"; fail=1; fi
}
bar() { stub "$cfg/statusbar/scripts/$1" "$2"; }
local_bar() { stub "$cfg/statusbar-local/scripts/$1" "$2"; }
order() { printf '%s\n' "$@" > "$cfg/lockscreen/order"; }
first() { cat "$tmp/first" | tr '\n' '|'; }
lock() { sh "$repo/home/.local/bin/lock_screen" "$@"; }

bar battery "printf '\\003\\357\\200\\200\\004 17%%'"
bar weather "echo +28C"
bar empty ":"
bar noisy "printf 'a\\001b\\002c\\007d\\033e\\n'"
bar multi "printf 'one\\ntwo\\n'"
bar slow "sleep 30; echo late"
bar fail "echo partial; exit 3"
local_bar weather "echo local-weather"

order battery weather
lock; check "scripts share one line, local one shadows the repo one" "$(first)" "$(printf '\357\200\200 17%%    local-weather|')"
check "info file is world readable" "$(cat "$tmp/mode")" 644
rm -f "$cfg/statusbar-local/scripts/weather"

order weather empty missing '' '# note' battery
lock; check "empty, missing, blank and comment entries are skipped, no stray gaps" "$(first)" "$(printf '+28C    \357\200\200 17%%|')"

order noisy
lock; check "control bytes are stripped" "$(first)" "abcde|"

order multi
lock; check "only the first line of a script is kept" "$(first)" "one|"

order slow weather
start=$(date +%s); lock; end=$(date +%s)
check "a hung script is cut off after 5s" "$(first)" "+28C|"
check "hung script does not stall for long" "$([ $((end - start)) -lt 10 ] && echo fast)" fast

order fail
lock; check "failing script output still shows" "$(first)" "partial|"

rm -f "$cfg/lockscreen/order"
lock; check "missing order file gives an empty info file" "$(first)" ""

order weather
lock systemctl suspend
check "arguments reach slock" "$(cat "$tmp/args")" "systemctl suspend"
check "info file is gone after the lock ends" "$([ -e "$(cat "$tmp/path")" ] && echo left)" ""

echo '9 mpv --wid=0x3600001 --loop-playlist=inf video' > "$tmp/procs"; : > "$tmp/x"
SLOCK_WAIT=0.5 lock
check "video wallpaper makes slock see-through" "$(cat "$tmp/transparent")" 1
check "video is raised, then lowered and dunst resumed after unlock" "$(tr '\n' ';' < "$tmp/x")" \
	"dunst set-paused true;windowraise 0x3600001;windowlower 0x3600001;dunst set-paused false;"
rm "$tmp/procs"
lock; check "no video wallpaper keeps the image" "$(cat "$tmp/transparent")" ""

SLOCK_RC=7 lock; check "slock exit code is passed on" "$?" 7

echo +28C > "$tmp/v"
bar live 'cat '"$tmp"'/v'
order live
( sleep 0.3; echo +30C > "$tmp/v" ) &
SLOCK_WAIT=2.5 lock
check "info refreshes while locked" "$(cat "$tmp/first")|$(cat "$tmp/last")" "+28C|+30C"
check "refresh loop stops with the lock" "$(pgrep -f "$repo/home/.local/bin/lock_screen" || echo stopped)" stopped

exit $fail
