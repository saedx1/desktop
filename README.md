# desktop

My Arch + dwm setup with a macOS look.

![desktop](docs/desktop-btop.png)

## Install

Needs Arch Linux with `yay`, `sudo` and a network connection.

```sh
git clone https://github.com/saedx1/desktop
cd desktop && ./install.sh
```

The script asks which status bar blocks to show, your city (for weather and prayer times, if you enable them) and units. If a file it wants to link already exists in `$HOME`, it asks before replacing it and saves your copy first as `<file>.bak` in the same folder (`.bak.<epoch>` if that exists). Re-running is safe. Then log out and back in.

## Make it yours

Per-machine settings live outside the repo and are loaded if present:

- `~/.config/profile/env.local`: env vars, `PATH`, `EDITOR`, `TERMINAL`, `BROWSER`, `IDLE_LOCK_MINUTES` (default 10, 0 turns idle lock off).
- `~/.config/zsh/local.zsh`: your own aliases and functions.
- `~/.config/x11/xprofile.local`: X startup commands (hardware tweaks, monitors).
- `~/.config/sxhkd/sxhkdrc.local`: extra key bindings.
- `~/.screenlayout/<outputs>.sh`: monitor layout for that set of external outputs, e.g. `DP-3-1+DP-3-3.sh` (save one from arandr). `mons` applies it on plug/unplug.
- `~/.fehbg`: your wallpaper (a solid color is used without it). It sits under shuffled Apple TV night aerials (Dubai, Hong Kong, London, New York, San Francisco) played by mpv; set `WALLPAPER_VIDEO` in `env.local` to another video or folder, or to `none` for the still image. After `IDLE_LOCK_MINUTES` the aerials cover the screen, and the first key press or mouse move brings up `lock_screen`.
- `~/.config/lockscreen-local/order`: scripts listed on the lock screen.
- `~/.config/statusbar-local/`: block order, city, units and per-block overrides (see Status bar).

Optional tool the configs use when present: `herdr` (`~/.config/herdr`).

## Layout

- `suckless/<name>/`: `base` is the upstream commit, `<name>.diff` holds my source changes on top of it, and `config.h` is the config. Builds happen in `~/.cache/suckless/<name>`.
- `home/`: dotfiles, symlinked into `$HOME`. Editing either side edits the repo.
- `captive_portal` (started from `xprofile`) watches `nmcli monitor` and opens the sign-in page when NetworkManager reports a captive portal. It relies on the connectivity check Arch enables by default.
- slock is built from `suckless/slock/`: wallpaper background plus a centered clock and date. `lock_screen` (used by the lock key, idle lock and `sleep_pc`) adds one line per status bar script named in `lockscreen/order` (battery, weather, wifi, next prayer by default); override the list in `~/.config/lockscreen-local/order`. Idle lock runs after `IDLE_LOCK_MINUTES` (see above).
- dmenu is built from `suckless/dmenu/` like dwm and st. It ranks matches like fzf (same scoring and query syntax: `'exact`, `^prefix`, `suffix$`, `!not`, `a | b`).

## Changing dwm or st

- Config only: edit `suckless/dwm/config.h`, then run `./install.sh dwm`.
- Source: edit files in `~/.cache/suckless/dwm`, then save the diff with `git -C ~/.cache/suckless/dwm diff -- . ':!config.h' > suckless/dwm/dwm.diff` and run `./install.sh dwm`.

## Status bar

`status_bar` reads `~/.config/statusbar-local/order` (picked during install), falling back to `~/.config/statusbar/order`. Every line names a script in `scripts/`. A `---` line splits the centered part of the bar from the right part.

Every block always shows; scripts print nothing (so hide) when they don't apply, e.g. `battery_level` and `backlight` on a desktop. Per-machine overrides go in `~/.config/statusbar-local/`, which is not in this repo:

- `scripts/<name>` and `clicks/<name>` take priority over the repo's.
- `location` holds the city for the weather and prayer blocks. Set it with `set_location` (type-ahead picker) or `set_location 'City, Region'`. `units` holds `metric` or `imperial` for the weather block; without it those two blocks stay hidden.

A click runs `clicks/<name>` with the mouse button number. Block output can use `\003` through `\007` to switch color (dim, normal, red, orange, blue).

## License

MIT for my files (see `LICENSE`). The patched suckless programs keep their upstream licenses.

Wallpaper: "Color Waves" from [r/wallpaper](https://www.reddit.com/r/wallpaper/comments/11iznh8/color_waves_38402160/). It is not covered by the MIT license; see the post for its source and terms. The aerial videos belong to Apple and are not covered by the MIT license either; `install.sh` downloads them from Apple's screensaver CDN.
