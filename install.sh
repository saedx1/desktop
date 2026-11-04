#!/bin/sh
# Sets up packages, SF fonts, patched dwm, st and dmenu, dotfile symlinks and app themes; "./install.sh dwm" only rebuilds dwm.
set -eu

repo=$(cd "$(dirname "$0")" && pwd)
src=${XDG_CACHE_HOME:-$HOME/.cache}/suckless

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
		--- | @* | '') printf '%s\n' "$line" ;;
		*) ask "Show $line in the status bar?" y && printf '%s\n' "$line" ;;
		esac
		if [ "$line" = --- ]; then
			for n in $extras; do ask "Show $n in the status bar?" n && printf '%s\n' "$n"; done
		fi
	done <"$cfg/order" >"$1.tmp"
	mv "$1.tmp" "$1"
}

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

yay -S --needed base-devel git curl jq 7zip libx11 libxinerama libxft fribidi xorg-xsetroot \
	picom dunst plank dconf sxhkd feh libnotify libpulse brightnessctl python-gobject gtk3 \
	ttf-jetbrains-mono ttf-joypixels ttf-nerd-fonts-symbols-mono \
	whitesur-gtk-theme whitesur-icon-theme apple_cursor

dmg_fonts SF-Pro.dmg "$HOME/.local/share/fonts/sf-pro" 'SF-Pro-[TD]*.otf'
dmg_fonts SF-Mono.dmg "$HOME/.local/share/fonts/sf-mono" 'SF-Mono-*.otf'

build dwm
build st
build dmenu

cd "$repo/home"
find . -type f | while read -r f; do
	f=${f#./}
	[ "$(readlink "$HOME/$f")" = "$repo/home/$f" ] && continue
	mkdir -p "$(dirname "$HOME/$f")"
	if [ -e "$HOME/$f" ] || [ -L "$HOME/$f" ]; then
		bak="$HOME/$f.bak"
		[ -e "$bak" ] && bak="$bak.$(date +%s)"
		mv "$HOME/$f" "$bak"
		echo "moved existing $HOME/$f to $bak"
	fi
	ln -s "$repo/home/$f" "$HOME/$f"
done
local_bar=${XDG_CONFIG_HOME:-$HOME/.config}/statusbar-local
mkdir -p "$local_bar/scripts" "$local_bar/clicks"
[ -e "$local_bar/order" ] || pick_blocks "$local_bar/order"

dock=/net/launchpad/plank/docks/dock1/
dconf write "${dock}theme" "'Transparent'"
dconf write "${dock}hide-mode" "'auto'"
dconf write "${dock}icon-size" 48
dconf write "${dock}zoom-enabled" true
dconf write "${dock}zoom-percent" 150

if [ -f "$HOME/.claude.json" ]; then
	jq '.theme = "dark-ansi"' "$HOME/.claude.json" > "$HOME/.claude.json.tmp"
	cat "$HOME/.claude.json.tmp" > "$HOME/.claude.json"
	rm "$HOME/.claude.json.tmp"
fi

echo "Done. Log out and back in to start the new session."
