# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

Personal Arch Linux + dwm desktop with a macOS look, reproducible from one script. No build system or linter; everything is POSIX `sh` plus patched suckless C.

## Commands

- `./install.sh`: full setup (yay packages, SF fonts pulled from Apple DMGs, build dwm and st, symlink dotfiles, plank dconf). Idempotent; replaced files in `$HOME` go to `<file>.bak` (or `.bak.<epoch>` if that exists).
- `./install.sh dwm` / `./install.sh st`: rebuild and install just that program. Needs sudo for `make install`. New dwm takes effect after relogin.
- `sh tests/osd.sh`: checks `osd` and the audio block against stubbed `pactl`/`brightnessctl`/`dunstify`.
- `refresh_status_bar`: redraw the bar now (sends `USR1` to `status_bar`). `restart_status_bar`: restart it.

## Layout

- `suckless/<name>/`: `base` pins the upstream commit, `<name>.diff` holds source patches on top of it, `config.h` is the config. `install.sh` clones into `~/.cache/suckless/<name>`, force-checks-out `base`, runs `git clean -fdx`, applies the diff, and symlinks `config.h` in. Any uncommitted edits in the cache that aren't in the diff are wiped on rebuild.
- Changing dwm/st/dmenu source: edit in `~/.cache/suckless/<name>`, then regenerate the diff with `git -C ~/.cache/suckless/<name> diff -- . ':!config.h' > suckless/<name>/<name>.diff`. Config-only changes go in `suckless/<name>/config.h` directly.
- `home/`: mirrors `$HOME`; every file is symlinked individually, so editing either side edits the repo. A new file here needs `./install.sh` (or a manual `ln -s`) to appear in `$HOME`.
- Session start: `~/.config/x11/xinitrc` sources `xprofile` (starts `status_bar`, dunst, picom, sxhkd, etc.) then execs `dwm`. dwm's autostart patch runs `~/.local/share/dwm/autostart.sh`.
- dmenu is built like dwm and st (`suckless/dmenu/`); its patch centers it on screen, and colors/font live in its `config.h`.

## Status bar (spans shell and the dwm patch)

- `home/.local/bin/status_bar` loops every 15s (or on `USR1`), reads `~/.config/statusbar/order`, runs each named script from `scripts/` (5s timeout, empty output hides the block) and sets the root window name with `xsetroot`.
- Control bytes shared with the dwm patch (`statuswalk` in `dwm.diff`): `\001` starts a block, `\002` splits center from right (written for a `---` line in `order`), `\003`–`\007` switch color (dim, normal, red, orange, blue). Block scripts emit `\003`–`\007` themselves.
- Clicks: dwm counts `\001` markers to find the block index and spawns `status_click <index> <button>`. `status_click` maps the index to a name via `$XDG_RUNTIME_DIR/statusbar_blocks` (written by `status_bar` each draw) and execs `clicks/<name> <button>`.
- Per-machine overrides live outside the repo in `~/.config/statusbar-local/`: `scripts/<name>` and `clicks/<name>` shadow the repo's, and an `@foo` line in `order` expands to the lines of `statusbar-local/foo`.

## Conventions

- `EDITOR`/`TERMINAL`/`BROWSER` in `profile/env` only default when unset; per-machine values go in `~/.config/profile/env.local` (outside the repo). Hardware keys in `sxhkdrc` call `osd`.
- Scripts are POSIX `sh` (`#!/bin/sh`), with a one-line header comment saying what the script does.
- dwm/st C changes follow suckless style (tabs, K&R).
- Notifications inbox: the `notifications` block counts dunst's history; its click lists it in dmenu, opens the pick's link and removes it (right click clears). Original app actions can't be replayed once dunst closes a notification. Keep OSD/system popups out with `history_ignore` rules in `dunstrc`.

## Session restore

- `session_save` (from autostart) writes `~/.local/state/session/windows` every 30s: one `cd <cwd> && setsid -f <cmdline>` line per window PID (terminals use their shell's cwd). Tags aren't kept.
- xinitrc moves it to `last` when dwm quits cleanly. If it's still there at next login (crash, power loss, poweroff without quitting dwm), `session_save` moves it and `session_restore --ask` prompts in dmenu. `session_restore` reopens `last` manually anytime.
