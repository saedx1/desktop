#!/bin/sh
# Sets up packages, SF fonts, patched dwm, st and dmenu, dotfile symlinks and app themes; "./install.sh dwm" only rebuilds dwm.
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

yay -S --needed base-devel git curl jq fzf 7zip libx11 libxinerama libxft fribidi xorg-xsetroot \
	picom dunst plank dconf sxhkd feh libnotify libpulse brightnessctl python-gobject gtk3 xdotool xclip python-emoji \
	htop networkmanager bat fd scrot slock papirus-icon-theme noto-fonts \
	ttf-jetbrains-mono ttf-joypixels ttf-nerd-fonts-symbols-mono \
	whitesur-gtk-theme whitesur-icon-theme apple_cursor

dmg_fonts SF-Pro.dmg "$HOME/.local/share/fonts/sf-pro" 'SF-Pro-[TD]*.otf'
dmg_fonts SF-Mono.dmg "$HOME/.local/share/fonts/sf-mono" 'SF-Mono-*.otf'

build dwm
build st
build dmenu

link_dotfiles
mkdir -p "$local_bar/scripts" "$local_bar/clicks"
[ -e "$local_bar/order" ] || pick_blocks "$local_bar/order"
pick_weather_prayer

dock=/net/launchpad/plank/docks/dock1/
dconf write "${dock}theme" "'Transparent'"
dconf write "${dock}hide-mode" "'auto'"
dconf write "${dock}icon-size" 48
dconf write "${dock}zoom-enabled" true
dconf write "${dock}zoom-percent" 150

set_claude_theme

echo "Done. Log out and back in to start the new session."
