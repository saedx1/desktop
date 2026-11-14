# desktop

My Arch + dwm setup with a macOS look.

## Install

```sh
git clone https://github.com/saedx1/desktop ~/repos/desktop
~/repos/desktop/install.sh
```

Then log out and back in. Re-running is safe. Any file it would replace in `$HOME` is moved to `<file>.bak` first.

## Layout

- `suckless/<name>/`: `base` is the upstream commit, `<name>.diff` holds my source changes on top of it, and `config.h` is the config. Builds happen in `~/.cache/suckless/<name>`.
- `home/`: dotfiles, symlinked into `$HOME`. Editing either side edits the repo.
- dmenu is the stock Arch package. Its colors and font come from the dmenu flags in dwm's `config.h`.

## Changing dwm or st

- Config only: edit `suckless/dwm/config.h`, then run `./install.sh dwm`.
- Source: edit files in `~/.cache/suckless/dwm`, then save the diff with `git -C ~/.cache/suckless/dwm diff -- . ':!config.h' > suckless/dwm/dwm.diff` and run `./install.sh dwm`.

## Status bar

`status_bar` reads `~/.config/statusbar/order`. Every line names a script in `scripts/`. A `---` line splits the centered part of the bar from the right part.

Every block always shows; scripts print nothing (so hide) when they don't apply, e.g. `battery_level` and `backlight` on a desktop or `wifi_name` without wifi. Per-machine overrides go in `~/.config/statusbar-local/`, which is not in this repo:

- `scripts/<name>` and `clicks/<name>` take priority over the repo's.

A click runs `clicks/<name>` with the mouse button number. Block output can use `\003` through `\007` to switch color (dim, normal, red, orange, blue).
