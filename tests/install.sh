#!/bin/sh
# Runs install.sh's prompt and dotfile functions against a temp HOME with scripted answers.
set -u

root=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0
check() {
	if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: got '$2' want '$3'"; fail=1; fi
}

export HOME=$tmp/home XDG_CONFIG_HOME=$tmp/home/.config XDG_CACHE_HOME=$tmp/home/.cache
mkdir -p "$HOME"
INSTALL_LIB=1 . "$root/install.sh"
set +e
repo=$tmp/repo
local_bar=$XDG_CONFIG_HOME/statusbar-local
mkdir -p "$local_bar"

have_tty() { return 0; }

# answers are popped from this file, one per ask; an empty queue takes the default
ask() {
	echo "$1" >> "$tmp/questions"
	case $1 in *"${DECLINE:-@@none@@}"*) return 1 ;; esac
	a=$(sed -n 1p "$tmp/answers" 2>/dev/null)
	sed -i 1d "$tmp/answers" 2>/dev/null
	case ${a:-$2} in [yY]*) return 0 ;; *) return 1 ;; esac
}
answers() { printf '%s\n' "$@" > "$tmp/answers"; : > "$tmp/questions"; }

# link_dotfiles
mkdir -p "$repo/home/.config/app" "$repo/home/.local/bin"
echo new-rc > "$repo/home/.config/app/rc"
echo new-bin > "$repo/home/.local/bin/tool"
echo new-fresh > "$repo/home/.zshrc"
mkdir -p "$HOME/.config/app"
echo mine > "$HOME/.config/app/rc"
echo mine-zsh > "$HOME/.zshrc"
answers
DECLINE=.zshrc link_dotfiles
check "fresh file is linked without asking" "$(readlink "$HOME/.local/bin/tool")" "$repo/home/.local/bin/tool"
check "asks once per existing file" "$(wc -l < "$tmp/questions" | tr -d ' ')" 2
check "overwrite answer replaces with a link" "$(readlink "$HOME/.config/app/rc")" "$repo/home/.config/app/rc"
check "overwrite keeps a backup next to it" "$(cat "$HOME/.config/app/rc.bak")" mine
check "declined file is left alone" "$(cat "$HOME/.zshrc")" mine-zsh
check "declined file has no backup" "$(ls "$HOME"/.zshrc.bak* 2>/dev/null | wc -l | tr -d ' ')" 0
check "question names the backup path" "$(grep -c 'app/rc already exists.*saved first as .*app/rc.bak' "$tmp/questions")" 1

answers
DECLINE=.zshrc link_dotfiles
check "rerun does not ask about our own links" "$(wc -l < "$tmp/questions" | tr -d ' ')" 1
check "rerun still skips the declined file by asking" "$(grep -c '\.zshrc already exists' "$tmp/questions")" 1

rm "$HOME/.config/app/rc"; echo again > "$HOME/.config/app/rc"
answers y
link_dotfiles
check "second backup does not clobber the first" "$(cat "$HOME/.config/app/rc.bak")" mine
check "second backup gets an epoch suffix" "$(cat "$HOME"/.config/app/rc.bak.* | head -1)" again

ln -sf /nonexistent "$HOME/.zshrc"
answers y
link_dotfiles
check "dangling symlink is backed up too" "$(readlink "$HOME/.zshrc")" "$repo/home/.zshrc"

# pick_blocks: opt-in extras default to no, listed blocks default to yes
mkdir -p "$repo/home/.config/statusbar/scripts"
printf '%s\n' --- cpu weather > "$repo/home/.config/statusbar/order"
for n in cpu weather prayer pkgs; do : > "$repo/home/.config/statusbar/scripts/$n"; done
answers
pick_blocks "$local_bar/order"
check "defaults keep listed blocks and skip extras" "$(tr '\n' ' ' < "$local_bar/order")" "--- cpu weather "
check "extras are offered" "$(grep -c 'Show prayer\|Show pkgs' "$tmp/questions")" 2
answers y y n n
pick_blocks "$local_bar/order"
check "answers pick blocks and opt in to extras" "$(tr '\n' ' ' < "$local_bar/order")" "--- pkgs prayer "

# units and city prompts only follow enabled blocks
rm -f "$local_bar/units" "$local_bar/location"
cat > "$tmp/set_location" <<'S'
#!/bin/sh
echo called >> "$XDG_CONFIG_HOME/set_location.log"
[ -f "$XDG_CONFIG_HOME/fail_once" ] && { rm "$XDG_CONFIG_HOME/fail_once"; exit 1; }
echo "LOC_LAT=1" > "$XDG_CONFIG_HOME/statusbar-local/location"
S
chmod +x "$tmp/set_location"
mkdir -p "$repo/home/.local/bin"; cp "$tmp/set_location" "$repo/home/.local/bin/set_location"

printf '%s\n' --- cpu time > "$local_bar/order"
answers
pick_weather_prayer
check "no weather or prayer: no prompts" "$(wc -l < "$tmp/questions" | tr -d ' ')" 0
check "no weather or prayer: no files" "$(ls "$local_bar/units" "$local_bar/location" 2>/dev/null | wc -l | tr -d ' ')" 0

printf '%s\n' --- prayer > "$local_bar/order"
answers y
pick_weather_prayer
check "prayer only: no units prompt" "$(grep -c Fahrenheit "$tmp/questions")" 0
check "prayer only: city saved" "$(cat "$local_bar/location")" "LOC_LAT=1"
check "prayer only: no units file" "$(ls "$local_bar/units" 2>/dev/null | wc -l | tr -d ' ')" 0

rm -f "$local_bar/location"; printf '%s\n' --- weather > "$local_bar/order"
answers y y
pick_weather_prayer
check "weather: imperial answer" "$(cat "$local_bar/units")" imperial
rm -f "$local_bar/units" "$local_bar/location"
answers n n
pick_weather_prayer
check "weather: metric by default" "$(cat "$local_bar/units")" metric
check "weather: declining the city writes none" "$(ls "$local_bar/location" 2>/dev/null | wc -l | tr -d ' ')" 0

answers
pick_weather_prayer
check "existing choices are not asked again" "$(wc -l < "$tmp/questions" | tr -d ' ')" 1

rm -f "$local_bar/location" "$XDG_CONFIG_HOME/set_location.log"; touch "$XDG_CONFIG_HOME/fail_once"
answers y y n
pick_location
check "failed lookup retries only when asked" "$(wc -l < "$XDG_CONFIG_HOME/set_location.log" | tr -d ' ')" 2
rm -f "$local_bar/location" "$XDG_CONFIG_HOME/set_location.log"; touch "$XDG_CONFIG_HOME/fail_once"
answers y n
pick_location
check "failed lookup gives up on no" "$(wc -l < "$XDG_CONFIG_HOME/set_location.log" | tr -d ' ')" 1

# no terminal: existing files are kept, never replaced silently
have_tty() { return 1; }
echo keep-me > "$HOME/.config/app/rc"
answers y
link_dotfiles >/dev/null
check "no terminal keeps existing files" "$(cat "$HOME/.config/app/rc")" keep-me
have_tty() { return 0; }
rm -f "$HOME/.config/app/rc"; ln -s "$repo/home/.config/app/rc" "$HOME/.config/app/rc"

# set_claude_theme
set_claude_theme
check "no claude.json: nothing happens" "$(ls "$HOME"/.claude.json* 2>/dev/null | wc -l | tr -d ' ')" 0
echo '{"theme":"light","keep":1}' > "$HOME/.claude.json"
answers n
set_claude_theme
check "declined theme leaves the file" "$(jq -c . "$HOME/.claude.json")" '{"theme":"light","keep":1}'
answers y
set_claude_theme
check "accepted theme changes only the theme" "$(jq -c . "$HOME/.claude.json")" '{"theme":"dark-ansi","keep":1}'
check "no temp file is left behind" "$(ls "$HOME"/.claude.json.?????? 2>/dev/null | wc -l | tr -d ' ')" 0
check "claude.json is backed up first" "$(jq -c .theme "$HOME/.claude.json.bak")" '"light"'

exit $fail
