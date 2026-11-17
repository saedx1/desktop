#!/bin/sh
# Runs emoji against stubbed dmenu, xclip and xdotool.
set -u

repo=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0

stub() { printf '#!/bin/sh\n%s\n' "$2" > "$tmp/$1"; chmod +x "$tmp/$1"; }
stub dmenu 'cat > '"$tmp"'/menu; [ -s '"$tmp"'/choice ] && cat '"$tmp"'/choice || exit 1'
stub xclip 'cat > '"$tmp"'/clip'
stub xdotool 'echo "$*" > '"$tmp"'/typed'
stub setxkbmap 'if [ "$1" = -query ]; then echo "layout:     $(cat '"$tmp"'/layout)"; else echo "$1" >> '"$tmp"'/xkb; fi'
echo us > "$tmp/layout"
PATH=$tmp:$PATH
export XDG_CACHE_HOME=$tmp/cache

check() {
	if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: got '$2' want '$3'"; fail=1; fi
}
run() { sh "$repo/home/.local/bin/emoji"; }
pick() { printf '%s\n' "$1" > "$tmp/choice"; rm -f "$tmp/typed" "$tmp/clip"; run; }

: > "$tmp/choice"; run
check "esc types nothing" "$(ls "$tmp/typed" "$tmp/cache" 2>/dev/null)" ""

pick "👍 thumbs up thumbsup +1"
check "types the pick" "$(cat "$tmp/typed")" "type --clearmodifiers -- 👍"
check "copies the pick" "$(cat "$tmp/clip")" "👍"
check "menu lists emoji with names" "$(grep -c '^🥇 1st place medal' "$tmp/menu")" 1
check "menu has no skin tones" "$(grep -c 'skin tone' "$tmp/menu")" 0
check "menu has no duplicates" "$(cut -d' ' -f1 "$tmp/menu" | sort | uniq -d | wc -l)" 0

pick "🎉 party popper tada"
pick "👍 thumbs up thumbsup +1"
check "recents: newest first, deduped" "$(cut -d' ' -f1 "$tmp/cache/emoji_recent" | tr '\n' ' ')" "👍 🎉 "
printf "\n" > "$tmp/choice"; run
check "recents lead the menu" "$(head -1 "$tmp/menu" | cut -d' ' -f1)" "👍"

printf '\n' > "$tmp/choice"; rm -f "$tmp/typed"; run
check "blank pick types nothing" "$(ls "$tmp/typed" 2>/dev/null)" ""

: > "$tmp/cache/emoji_recent"
for e in 😀 😃 😄 😁 😆 😅 🤣 😂 🙂 🙃 😉 😊 😇 🥰 😍 🤩 😘 😗 😚 😙 😋; do pick "$e x"; done
check "recents capped at 20" "$(wc -l < "$tmp/cache/emoji_recent")" 20

echo ara > "$tmp/layout"; rm -f "$tmp/xkb"; pick "👍 thumbs up"
check "arabic layout: us while picking, restored after" "$(tr '\n' ' ' < "$tmp/xkb")" "us ara "
echo us > "$tmp/layout"; rm -f "$tmp/xkb"; pick "👍 thumbs up"
check "us layout left alone" "$(cat "$tmp/xkb" 2>/dev/null)" ""
echo ara > "$tmp/layout"; rm -f "$tmp/xkb"; : > "$tmp/choice"; run
printf '\n' > "$tmp/choice"; run
check "layout restored on esc" "$(tr '\n' ' ' < "$tmp/xkb")" "us ara us ara "

exit $fail
