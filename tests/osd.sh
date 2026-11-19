#!/bin/sh
# Runs osd and the audio_level block against stubbed pactl, brightnessctl and dunst.
set -u

repo=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0

stub() { printf '#!/bin/sh\n%s\n' "$2" > "$tmp/$1"; chmod +x "$tmp/$1"; }
stub pactl 'd='"$tmp"'
case "$1" in
get-sink-volume) [ -s $d/vol ] && echo "Volume: front-left: 1 / $(cat $d/vol)% / 0 dB, front-right: 1 / $(cat $d/vol)% / 0 dB" ;;
set-sink-volume) v=$(( $(cat $d/vol) ${3%%%} )); [ $v -lt 0 ] && v=0; echo $v > $d/vol ;;
get-sink-mute) echo "Mute: $(cat $d/mute)" ;;
set-sink-mute) [ "$3" = toggle ] && { [ "$(cat $d/mute)" = yes ] && echo no || echo yes; } > $d/mute.n && mv $d/mute.n $d/mute; [ "$3" = 0 ] && echo no > $d/mute ;;
get-source-mute) echo "Mute: $(cat $d/mic)" ;;
set-source-mute) { [ "$(cat $d/mic)" = yes ] && echo no || echo yes; } > $d/mic.n && mv $d/mic.n $d/mic ;;
esac'
stub dunstify 'echo "$*" > '"$tmp"'/popup'
stub refresh_status_bar ':'
stub brightnessctl 'echo "$3" > '"$tmp"'/bset; [ -s '"$tmp"'/bri ] && echo "intel_backlight,backlight,4850,$(cat '"$tmp"'/bri)%,19393"'
PATH=$tmp:$PATH

check() {
	if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: got '$2' want '$3'"; fail=1; fi
}
osd() { sh "$repo/home/.local/bin/osd" "$@"; }

echo 50 > "$tmp/vol"; echo yes > "$tmp/mute"; echo no > "$tmp/mic"
osd vol-up
check "vol-up adds 5 and unmutes" "$(cat "$tmp/vol") $(cat "$tmp/mute")" "55 no"
check "vol popup" "$(cat "$tmp/popup")" "-a Volume -u low -h string:x-dunst-stack-tag:Volume -i audio-volume-high -h int:value:55 Volume: 55%"

echo 98 > "$tmp/vol"; osd vol-up
check "vol-up clamps at 100" "$(cat "$tmp/vol")" 100
echo 150 > "$tmp/vol"; osd vol-up
check "vol-up leaves boosted volume alone" "$(cat "$tmp/vol")" 150
osd vol-down
check "vol-down from boosted steps by 5" "$(cat "$tmp/vol")" 145
echo 3 > "$tmp/vol"; osd vol-down
check "vol-down clamps at 0" "$(cat "$tmp/vol")" 0

osd vol-mute
check "vol-mute shows muted" "$(cat "$tmp/popup")" "-a Volume -u low -h string:x-dunst-stack-tag:Volume -i audio-volume-muted -h int:value:0 Volume muted"

: > "$tmp/vol"; rm -f "$tmp/popup"; osd vol-up
check "no sink exits 1 without popup" "$?$( [ -e "$tmp/popup" ] && echo popup)" 1
osd vol-mute
check "no sink mute exits 1 without popup" "$?$( [ -e "$tmp/popup" ] && echo popup)" 1

osd mic-mute
check "mic-mute toggles" "$(cat "$tmp/mic")" yes
check "mic popup" "$(cat "$tmp/popup")" "-a Mic -u low -h string:x-dunst-stack-tag:Mic -i microphone-sensitivity-muted-symbolic Microphone muted"

echo 50 > "$tmp/bri"; osd bright-up
check "bright-up" "$(cat "$tmp/bset")" "5%+"
check "bright popup" "$(cat "$tmp/popup")" "-a Brightness -u low -h string:x-dunst-stack-tag:Brightness -i display-brightness-symbolic -h int:value:50 Brightness: 50%"
osd bright-down
check "bright-down" "$(cat "$tmp/bset")" "5%-"
: > "$tmp/bri"; osd bright-down
check "no backlight exits 1" "$?" 1

osd bogus 2>/dev/null
check "unknown arg exits 2" "$?" 2

bar() { sh "$repo/home/.config/statusbar/scripts/audio_level" | tr -d '\003'; }
echo 40 > "$tmp/vol"; echo no > "$tmp/mute"; echo no > "$tmp/mic"
check "bar on" "$(bar)" "󰕾"
echo yes > "$tmp/mute"; echo yes > "$tmp/mic"
check "bar muted with mic" "$(bar)" "󰖁 󰍭"
echo no > "$tmp/mute"; echo 0 > "$tmp/vol"; echo no > "$tmp/mic"
check "bar at 0%" "$(bar)" "󰖁"
: > "$tmp/vol"
check "bar hidden without sink" "$(bar)" ""

exit $fail
