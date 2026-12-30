#!/bin/sh
# Sets up packages, SF fonts, patched dwm, st, dmenu and slock, dotfile symlinks and app themes; "./install.sh dwm" only rebuilds dwm (same for st, dmenu, slock).
set -eu

repo=$(cd "$(dirname "$0")" && pwd)
src=${XDG_CACHE_HOME:-$HOME/.cache}/suckless
local_bar=${XDG_CONFIG_HOME:-$HOME/.config}/statusbar-local

build() {
	[ -d "$src/$1/.git" ] || git clone -q "https://git.suckless.org/$1" "$src/$1"
	git -C "$src/$1" checkout -q -f "$(cat "$repo/suckless/$1/base")"
	git -C "$src/$1" clean -qfdx
	git -C "$src/$1" apply --whitespace=nowarn "$repo/suckless/$1/$1.diff"
	ln -s "$repo/suckless/$1/config.h" "$src/$1/config.h"
	make -C "$src/$1"
	sudo make -C "$src/$1" install
}

ask() {
	printf '%s [%s] ' "$1" "$([ "$2" = y ] && echo Y/n || echo y/N)" >/dev/tty
	read -r a </dev/tty
	case ${a:-$2} in [yY]*) return 0 ;; *) return 1 ;; esac
}

pick_blocks() {
	cfg="$repo/home/.config/statusbar"
	extras=""
	for s in "$cfg"/scripts/*; do
		grep -qx "${s##*/}" "$cfg/order" || extras="$extras ${s##*/}"
	done
	while IFS= read -r line; do
		case $line in
		--- | '') printf '%s\n' "$line" ;;
		*) ask "Show $line in the status bar?" y && printf '%s\n' "$line" ;;
		esac
		if [ "$line" = --- ]; then
			for n in $extras; do ask "Show $n in the status bar?" n && printf '%s\n' "$n"; done
		fi
	done <"$cfg/order" >"$1.tmp"
	mv "$1.tmp" "$1"
}

pick_location() {
	[ -e "$local_bar/location" ] && return 0
	ask "Set a city for weather and prayer times?" y || return 0
	until "$repo/home/.local/bin/set_location"; do
		ask "Try again?" n || return 0
	done
}

pick_units() {
	[ -e "$local_bar/units" ] && return 0
	if ask "Show weather in Fahrenheit and mph instead of Celsius and km/h?" n; then echo imperial; else echo metric; fi > "$local_bar/units"
}

pick_weather_prayer() {
	grep -qx weather "$local_bar/order" && pick_units
	grep -qxE 'weather|prayer' "$local_bar/order" && pick_location
	return 0
}

have_tty() { (: </dev/tty) 2>/dev/null; }

backup_path() {
	bak="$1.bak"
	if [ -e "$bak" ] || [ -L "$bak" ]; then bak="$bak.$(date +%s)"; fi
	printf '%s' "$bak"
}

link_dotfiles() {
	(cd "$repo/home" && find . -type f) | while IFS= read -r f; do
		f=${f#./}
		dst=$HOME/$f
		[ "$(readlink "$dst")" = "$repo/home/$f" ] && continue
		mkdir -p "$(dirname "$dst")"
		if [ -e "$dst" ] || [ -L "$dst" ]; then
			have_tty || { echo "kept $dst (no terminal to ask on)"; continue; }
			bak=$(backup_path "$dst")
			ask "$dst already exists. Replace it? Your file is saved first as $bak" y || { echo "kept $dst"; continue; }
			mv "$dst" "$bak"
			echo "saved your old file as $bak"
		fi
		ln -s "$repo/home/$f" "$dst"
	done
}

set_claude_theme() {
	[ -f "$HOME/.claude.json" ] || return 0
	ask "Set the Claude Code theme to dark-ansi? Your ~/.claude.json is saved first." y || return 0
	cp "$HOME/.claude.json" "$(backup_path "$HOME/.claude.json")"
	tmp=$(umask 077 && mktemp "$HOME/.claude.json.XXXXXX")
	if jq '.theme = "dark-ansi"' "$HOME/.claude.json" > "$tmp"; then cat "$tmp" > "$HOME/.claude.json"; fi
	rm -f "$tmp"
}

[ -n "${INSTALL_LIB:-}" ] && return 0

if [ $# -gt 0 ]; then
	for r in "$@"; do build "$r"; done
	exit 0
fi

dmg_fonts() {
	[ -d "$2" ] && return
	tmp=$(mktemp -d)
	curl -fL -o "$tmp/f.dmg" "https://devimages-cdn.apple.com/design/resources/download/$1"
	7z e "$tmp/f.dmg" -o"$tmp" -y -r '*.pkg' >/dev/null
	7z x -txar "$tmp"/*.pkg -o"$tmp/x" -y >/dev/null
	7z x "$tmp"/x/*.pkg/Payload -o"$tmp/p" -y >/dev/null
	7z x "$tmp/p/Payload~" -o"$tmp/p" -y >/dev/null
	mkdir -p "$2"
	cp "$tmp"/p/Library/Fonts/$3 "$2/"
	rm -r -- "$tmp"
	fc-cache -f "$2"
}

yay -S --needed base-devel git curl jq fzf 7zip libx11 libxinerama libxft fribidi xorg-xsetroot imlib2 pango \
	picom dunst sxhkd feh mpv xwinwrap-git xprintidle libnotify libpulse brightnessctl xdotool xclip python-emoji \
	htop networkmanager bat fd scrot xss-lock papirus-icon-theme noto-fonts \
	ttf-jetbrains-mono ttf-joypixels ttf-nerd-fonts-symbols-mono \
	whitesur-gtk-theme whitesur-icon-theme apple_cursor

dmg_fonts SF-Pro.dmg "$HOME/.local/share/fonts/sf-pro" 'SF-Pro-[TD]*.otf'
dmg_fonts SF-Mono.dmg "$HOME/.local/share/fonts/sf-mono" 'SF-Mono-*.otf'

build dwm
build st
build dmenu
build slock
sudo install -Dm644 "$repo/home/.local/share/wallpapers/waves.png" /usr/local/share/slock/lock.png

link_dotfiles
aerials="$HOME/.local/share/wallpapers/aerials"
mkdir -p "$aerials"
while read -r sum name; do
	[ -f "$aerials/$name" ] && continue
	curl -fL -o "$aerials/$name.part" "http://a1.phobos.apple.com/us/r1000/000/Features/atv/AutumnResources/videos/$name" &&
		echo "$sum  $aerials/$name.part" | sha256sum -c --quiet &&
		mv "$aerials/$name.part" "$aerials/$name"
	rm -f "$aerials/$name.part"
done <<EOF
8fea2c3219502c182c5cdf5f2a60823ba9e1470695fee09bf50582148caec025 comp_DB_D011_D009_SIGNCMP_v15_6Mbps.mov
b94e47e9dd595139bf5b2f667a9b48fef60326916ad256a405ba1698325fc607 comp_HK_B005_C011_t9_6M_tag0.mov
a89acdab0d243af6718f2129af9ab8526d8fb2b67c36500a43b93f7bf041c67b b3-1.mov
81f7885c6fa16b76fbb417e7d22635de914589e89be7937d9e51627c60c4b6c5 b2-3.mov
8e013f1aab131a8dbe6c1164e8fef30fc8e0da665bccac006abf6a966d0484d9 b1-4.mov
EOF
mkdir -p "$local_bar/scripts" "$local_bar/clicks"
[ -e "$local_bar/order" ] || pick_blocks "$local_bar/order"
pick_weather_prayer

set_claude_theme

echo "Done. Log out and back in to start the new session."
