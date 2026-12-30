# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

Personal Arch Linux + dwm desktop with a macOS look, reproducible from one script. No build system or linter; everything is POSIX `sh` plus patched suckless C.

## Commands

- `./install.sh`: full setup (yay packages, SF fonts pulled from Apple DMGs, build dwm and st, symlink dotfiles). Idempotent; replaced files in `$HOME` go to `<file>.bak` (or `.bak.<epoch>` if that exists).
- `./install.sh dwm` / `./install.sh st`: rebuild and install just that program. Needs sudo for `make install`. Mod+Shift+R restarts dwm in place to load a new build; windows and their tags survive, autostart doesn't rerun.
- `sh tests/osd.sh`, `sh tests/emoji.sh`, `sh tests/idle_lock.sh`, `sh tests/screensaver.sh`, `sh tests/captive_portal.sh`, `sh tests/lock_screen.sh`, `sh tests/location.sh` (set_location, weather, prayer), `sh tests/mons.sh` (monitor layouts) and `sh tests/install.sh` (prompts, backups): each runs against stubs in a temp dir.
- `refresh_status_bar`: redraw the bar now (sends `USR1` to `status_bar`). `restart_status_bar`: restart it.

## Layout

- `suckless/<name>/`: `base` pins the upstream commit, `<name>.diff` holds source patches on top of it, `config.h` is the config. `install.sh` clones into `~/.cache/suckless/<name>`, force-checks-out `base`, runs `git clean -fdx`, applies the diff, and symlinks `config.h` in. Any uncommitted edits in the cache that aren't in the diff are wiped on rebuild.
- slock is built the same way (`suckless/slock/`, pinned to the 1.7 tag). Its patch takes the background-image patch (Imlib2) and draws, with pangocairo, a clock, a date and extra lines in a bordered translucent panel. The extra lines come from the file named by `$SLOCK_INFO`, which `lock_screen` fills with the first line of each status bar script listed in `~/.config/lockscreen-local/order` (else `lockscreen/order`), stripped of control bytes and refreshed every 30s. Lock through `lock_screen` (not bare `slock`) so those lines appear. The image must be readable by `nobody`, so `install.sh` copies the wallpaper to `/usr/local/share/slock/lock.png`.
- Changing dwm/st/dmenu source: edit in `~/.cache/suckless/<name>`, then regenerate the diff with `git -C ~/.cache/suckless/<name> diff -- . ':!config.h' > suckless/<name>/<name>.diff`. Config-only changes go in `suckless/<name>/config.h` directly.
- `home/`: mirrors `$HOME`; every file is symlinked individually, so editing either side edits the repo. A new file here needs `./install.sh` (or a manual `ln -s`) to appear in `$HOME`.
- Session start: `~/.config/x11/xinitrc` sources `xprofile` (starts `status_bar`, dunst, picom, sxhkd, etc.) then execs `dwm`. dwm's autostart patch runs `~/.local/share/dwm/autostart.sh` if you create one.
- dmenu is built like dwm and st (`suckless/dmenu/`); its patch centers it on screen and swaps `match()` for fzf scoring (vendored `fzf.c`/`fzf.h`, ported from telescope-fzf-native with fzf 0.75 bonus rules; ties go to shorter, then earlier, items). Colors/font live in its `config.h`. New files in the cache need `git add -N` before regenerating the diff.

## Status bar (spans shell and the dwm patch)

- `home/.local/bin/status_bar` loops every 15s (or on `USR1`), reads `~/.config/statusbar-local/order` (written by `install.sh`'s block prompt) or else `~/.config/statusbar/order`, runs each named script from `scripts/` (5s timeout, empty output hides the block) and sets the root window name with `xsetroot`.
- Control bytes shared with the dwm patch (`statuswalk` in `dwm.diff`): `\001` starts a block, `\002` splits center from right (written for a `---` line in `order`), `\003`–`\007` switch color (dim, normal, red, orange, blue), and `\010` right after `\001` marks a block with a click script so dwm shows a hand cursor over it. Block scripts emit them themselves; the style is black/white/gray only: a dim icon (`\003`) then normal text (`\004`), no red/orange/blue.
- Clicks: dwm counts `\001` markers to find the block index and spawns `status_click <index> <button>`. `status_click` maps the index to a name via `$XDG_RUNTIME_DIR/statusbar_blocks` (written by `status_bar` each draw) and execs `clicks/<name> <button>`.
- Every block always shows; scripts print nothing when not applicable (no battery or backlight). Per-machine overrides live outside the repo in `~/.config/statusbar-local/`: `scripts/<name>` and `clicks/<name>` shadow the repo's. `location` there (written by `set_location`) feeds `weather` and `salah_times`; with no city set, both blocks hide.

## Conventions

- `EDITOR`/`TERMINAL`/`BROWSER` in `profile/env` only default when unset; per-machine values go in `~/.config/profile/env.local` (outside the repo). Hardware keys in `sxhkdrc` call `osd`. Personal stuff goes in the `*.local` files listed in the README (`env.local`, `zsh/local.zsh`, `xprofile.local`, `sxhkdrc.local`), never in the repo files.
- Scripts are POSIX `sh` (`#!/bin/sh`), with a one-line header comment saying what the script does.
- dwm/st C changes follow suckless style (tabs, K&R).
- Monitors: `xprofile` runs `mons` then `mons --watch`, which reruns it on drm udev events. With externals it runs `~/.screenlayout/<outputs joined by +>.sh` (e.g. `DP-3-1+DP-3-3.sh`, saved from arandr) or else chains them left to right with the laptop off; with none it turns the laptop on. It sets the wallpaper after (`~/.fehbg`, else the bundled one, else a solid color), then plays `~/.local/share/wallpapers/aerials` over it with mpv in xwinwrap (one per monitor; `WALLPAPER_VIDEO` overrides). It kills the old mpv and waits for it to exit before starting the new one, because the new window can reuse the old X window id.
- Screensaver: `idle_lock` runs `xss-lock -- screensaver`. When the session is really idle, `screensaver` raises the wallpaper windows above everything, waits for input (`xprintidle` going backwards), then starts `lock_screen` and lowers them. For suspend or `loginctl lock` (not idle) it locks straight away. The wallpaper mpv needs `--stop-screensaver=no`, or the X screensaver never fires. Don't start a second xwinwrap for it: xwinwrap parents new windows into any full-screen window it finds, so the video would end up behind your windows.
- Notifications inbox: the `notifications` block counts dunst's history; its click lists it in dmenu, opens the pick's link and removes it (right click clears). Original app actions can't be replayed once dunst closes a notification. Keep OSD/system popups out with `history_ignore` rules in `dunstrc`.
