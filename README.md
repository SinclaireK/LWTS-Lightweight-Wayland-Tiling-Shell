# LWTS

**Lightweight Wayland Tiling Shell**: a bar, dock, launcher, control center, notifications, lock screen and a settings app, written in QML for [Quickshell](https://quickshell.org) on a niri-based compositor. One code base for a desktop and a laptop.

> **Work in progress, one-person project.** LWTS is the author's daily-driven setup, built and maintained by a single person. Almost all development happens on the author's own computer, where the live files are the source of truth, and the project is stored locally for now. This repository is a showcase: it is updated rarely, in batches, and may lag well behind the real thing. This README is a draft as well. Expect rough edges and breaking changes, and do not count on quick replies to issues.

![LWTS desktop](docs/screenshots/hero.png)

## Look

LWTS is built on colour palettes and pixels. Every colour comes from a palette, and the dot-matrix details (pixel numerals, dotted rules, a dot-grid backdrop, icons turned into dots) are combined with a clean, everyday interface: a menu bar, a dock, a search launcher, a control center, a settings app with a sidebar.

![Bar drop panels](docs/screenshots/shutters.png)

## Lightweight and beautiful

Both are the point of the project, and a very large part of the work goes into them: the shell has to look good and has to stay light. Everything optional is a module that costs nothing while it is off, and the base holds only what is used every day. The shell even starts through a small wrapper that turns off transparent huge pages and limits malloc arenas, just to keep memory down.

## Highlights

The basics (bar, dock, notifications, lock screen) are all there. These are the parts that are more unusual:

- **Screenshots:** area and window capture with a built-in editor, and GIF capture.
- **Instant-replay clips:** the last seconds of a game are kept in memory and saved with a hotkey, like a built-in "save what just happened" feature. Capture goes through `gpu-screen-recorder` with the settings picked for your GPU.
- **Snapshots:** a Snapper page to see system snapshots, take a manual one, and check that the boot-menu sync is on.
- **Own game mode:** a "Lite" mode in three levels (plus a custom one) that switches off animations, blur, rounding, transparency, night light, idle and power saving while you play, a MangoHud overlay builder (you pick the metrics), per-game launch environment (Gamescope, DXVK, Proton variables) and GPU controls.
- **System optimisations:** tuning page with the CachyOS repository status, sched_ext schedulers, ananicy-cpp and systemd-oomd; kernels can be installed and removed from the settings with safeguards (a fallback kernel asks for a second click) and a Limine boot-menu page.
- **Safe root access:** system changes go through one small root helper with a whitelist of commands, not through a shell with sudo.
- **Auto-sort:** files that land in watched folders (Downloads) are sorted into subfolders by rules.
- **Smaller extras:** daily quests, notes, night light, a power timer.

### Settings app: unfinished

The settings app is **not finished and not final**. About half of its pages are placeholders: they were taken from other projects as a structure to start from and are not wired up yet. What has been really done by the author: wallpaper and themes, appearance, desktop and dock, lock screen, games (overlay, per-game environment, tuning, kernels), clips, auto-sort and snapshots. Treat the rest as a skeleton.

![Settings: wallpaper and themes](docs/screenshots/settings-themes.png)

![Lock screen](docs/screenshots/lock.png)

## Themes and palettes

39 palettes, with a dark and a light variant where the original has one: Ayu, Catppuccin (Latte, Macchiato, Mocha), Cyberdream, Dracula, Everforest, Flexoki, GitHub, Gruvbox (and Gruvbox Material), Iceberg, Kanagawa, Melange, Monokai, Moonfly, Moonstone, Nightfox, Night Owl, Nord, One, Oxocarbon, Poimandres, Rosé Pine, Solarized, Sonokai, Tokyo Night.

Moonstone is the neutral black-and-white palette with the red accent used in the screenshots. A palette is a small TOML file (background, foreground, accent, 16 ANSI colours and a role ramp), so adding one is a copy and an edit. Dark and light can follow a day/night schedule.

One switch repaints the shell and renders colour templates for the apps around it: GTK 3 and 4, Qt 5 and 6, Alacritty, btop, fastfetch, fish, rofi, VS Code, Discord, Spicetify, Steam, Telegram, MangoHud.

![Spotify and Discord themed by LWTS](docs/screenshots/apps.png)

## Fonts and icons

| Role | Font |
| --- | --- |
| Interface text | Inter |
| Micro caps, status values, key caps | Martian Mono |
| Dot-matrix numerals and large titles | Handjet |
| UI glyphs | Phosphor (Light, Regular, Bold, Fill) |

Inter is installed from the Arch package, Phosphor is bundled in this repo (MIT). Martian Mono and Handjet are SIL OFL fonts from Google Fonts and are **not bundled yet**.

App icons go through a monochrome engine: a shader turns every icon (tray, dock, launcher, notifications) into a dot-matrix glyph in the theme's ink. It can be switched back to the original colours in Settings. There is also a generated icon theme (`LWTS-Squircle`), a cursor generator and a set of UI sounds produced by scripts.

## Plans

Not promises, just where the author wants to go:

- Special K injection into games.
- A custom MangoHud overlay.
- Detailed system settings in a TUI, for advanced users who want to tune more than the usual pages allow.
- A cleaner project structure (the settings code is still one big file).
- Polish for the float mode.
- Setting up a whole Arch system with this shell: install it and forget about it.
- And more along these lines.

## Requirements

Arch-based systems only. LWTS runs on a **fork of niri that has not been published yet**, plus Quickshell. The other packages are listed in `packages.txt`.

## Install

The installer may not work. It is a stub, like the rest of this README, and has only been tried in a sandbox.

```
sudo pacman -S --needed git luajit
git clone <repository url> LWTS && cd LWTS
./install.lua --dry-run      # only show what would be done
./install.lua                # install
```

It installs the packages from `packages.txt` (asks first), copies `dotfiles/` into `~` and saves everything it replaces to `~/.local/state/lwts/install-backups/<date>/`, creates the empty personal files niri needs, and runs `niri validate`. `./install.lua --uninstall` puts the replaced files back. An existing `~/.config/niri/config.kdl` is replaced, so move your monitors into `~/.config/niri/outputs.kdl` yourself.

## Known problems

- About half of the project works and the other half does not. Everything changes very fast.
- What gets built is mostly what the author himself needs. He uses the shell every day, even in this unfinished state, because for now it suits him.
- Martian Mono and Handjet are not bundled, so on a fresh machine they fall back to whatever fontconfig picks.
- The settings pages that change the system need the root helper (`lwts-priv`) and its polkit policy, which are not in the repo yet.
- Some pieces are tied to the author's hardware (a mouse DPI tool, DDC brightness for two monitors) and only make sense with those devices.
- A few features still use the author's own folders (for example `~/Projects/LWTS` for config backups) and need a path change on another machine.

## Development

`main` is the default branch and has no installer. `dev` is the same plus the unfinished installer (`install.lua`) and the developer tools. There has been no release yet. Bugs, ideas and questions go to Issues.

Phosphor icon fonts are MIT. Several colour templates are based on [InioX/matugen-themes](https://github.com/InioX/matugen-themes).
