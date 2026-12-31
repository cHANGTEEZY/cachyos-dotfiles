<h1 align="center">
  <img src="docs/images/liquid-glass.svg" alt="Liquid Glass" width="100%">
</h1>

<p align="center">
  A Quickshell desktop for Hyprland on CachyOS and Arch Linux.
</p>

<p align="center">
  <a href="#features">Features</a> ·
  <a href="#install">Install</a> ·
  <a href="#keybindings">Shortcuts</a> ·
  <a href="#customize">Customize</a> ·
  <a href="docs/stage-manager.md">Stage Manager guide</a> ·
  <a href="https://github.com/cHANGTEEZY/cachyos-dotfiles/releases">Releases</a>
</p>

**Liquid Glass** brings app switching, search and desktop controls into one shell. Keep a browser and editor side by side with Hyprland's tiling layout, or turn on Stage Manager to focus on one app at a time. Toggle it off to bring the other windows back.

This repository includes the [Quickshell interface](config/quickshell/liquid-glass), [Hyprland Lua configuration](config/hypr), application settings and a desktop installer. The banner illustrates the menu bar, preview strip and dock.

![After Hours — animated tour of Liquid Glass, Stage Manager and the Chapple lock screen](docs/images/after-hours.webp)

**After Hours · Chapple Edition** · 43 seconds · [Download the 720p MP4](https://raw.githubusercontent.com/cHANGTEEZY/cachyos-dotfiles/main/docs/videos/after-hours.mp4)

See the wallpaper picker, CommandSpace, Stage Manager, menu bar and dock in action. The tour ends with the animated terminal screensaver and the handwritten Chapple lock screen.

## Features

### Stage Manager

Open two different apps on the same numbered workspace and press **Super + Shift + M**. The focused app stays in view. Other apps appear as tilted previews along the left edge, with windows from the same app stacked together.

- **Switch with a click or Alt + Tab.** Select a preview or dock icon to bring an app forward. Hold **Alt** and press **Tab** to open the window switcher; keep holding Alt to keep it open, then release Alt to switch. Keyboard focus follows the app while the pointer stays where you clicked.
- **Pick up where you left off.** Recent snapshots appear while fresh frames load. Each preview updates independently, so a slow window doesn't hold up the entire strip.
- **Return to tiling.** Toggle Stage Manager off to restore windows to their workspaces. The menu bar excludes the hidden parking workspace and clears the highlight on empty workspaces.

Stage Manager starts disabled. The preview strip runs separately from the menu bar and dock, with an icon fallback if capture fails. See the [Stage Manager guide](docs/stage-manager.md) for recovery steps and IPC commands.

### Spotlight and clipboard history

Press **Super + Space** to open Spotlight. Press **Tab** to switch between app search and clipboard history, or go straight to the clipboard with **Super + V**.

| Try this | What happens |
| --- | --- |
| Type part of an app name | Search apps by name or keyword, with support for typos. Press **Ctrl + D** to pin or unpin the selected app. |
| Enter `5 km to miles` or `144 / 12` | Preview the result and press **Enter** to copy it. |
| Type `> date` | Run a shell command with **Enter**. |
| Search for `lock`, `sleep` or `settings` | Run a session action or open Control Center. |
| Search clipboard history | Copy an entry with **Enter**, remove it with **Delete**, or press **Ctrl + Shift + Delete** to open the clear-history prompt. |

### Dock, menu bar and Control Center

| Surface | What you can do |
| --- | --- |
| **Dock** | Drag icons to reorder them. Right-click an app to keep it in the dock, remove it or quit it. |
| **Menu bar** | Switch workspaces, manage Wi-Fi and Bluetooth, adjust sound, control playback or click the date to open the world clock. Its control center also switches Dark Mode and the sound output. |
| **Control Center** | Press **Super + I** to choose a theme, adjust typography and motion, configure displays or look up shortcuts. |
| **Lock screen** | Press **Super + L** to lock with Liquid Glass. The startup script falls back to hyprlock if the Quickshell lock screen fails to load. |

### HomePod and other AirPlay speakers

Click the speaker icon in the menu bar and choose **Set Up AirPlay…**, or run [setup-airplay.sh](config/quickshell/liquid-glass/scripts/setup-airplay.sh). It builds [pw-airplay](https://github.com/superlemon57/pw-airplay), adds a small system clock service and opens the ports it needs in UFW. Each speaker then appears under **AirPlay** in the Sound menu, and in the control center when you click the output name in the Sound tile.

The speaker must be on the same network as the computer, not behind a second router. Sound arrives about 2.4 seconds late. Video players that read the reported delay stay in sync, but games do not.

Once a HomePod has been found, it gets its own icon in the menu bar. The panel behind it can:

- make the HomePod the sound output, and switch back to the previous one
- set its volume, which stays in step with the volume keys and with changes made on the HomePod
- show and control what is playing, from this computer or from a phone
- keep timers that ring on the HomePod, such as `12 pasta` or `1h 30m`

The timers belong to this computer. Apple gives other devices no access to the timers Siri keeps, and the HomePod's temperature and humidity can be read only by the Apple Home it is paired to.

## Install

Start with **CachyOS or Arch Linux**, Git and `yay`. The configuration uses Hyprland's Lua API and a UWSM session. The default installer reads the [desktop package list](packages/desktop.txt) and [AUR package list](packages/aur.txt).

> [!IMPORTANT]
> The [installer](install.sh) replaces matching configuration paths with symlinks to this checkout. It moves existing paths to timestamped backups such as `~/.config/hypr.bak.<timestamp>`. Review [home/](home) first, especially `home/.gitconfig` and the shell startup files. Keep the checkout in place after installation.

### 1. Get the dotfiles

```bash
git clone https://github.com/cHANGTEEZY/cachyos-dotfiles.git ~/cachyos-dotfiles
cd ~/cachyos-dotfiles
```

### 2. Match the configuration to your machine

- **Display** — Edit `MONITOR1`, `mode`, `position` and `scale` in [hyprland.lua](config/hypr/hyprland.lua). The included profile uses `DP-1` at `2560x1440@170`. In an existing Hyprland session, `hyprctl monitors` lists your outputs. A layout applied from **Control Center → Display** is saved to `config/hypr/modules/monitors.lua` and takes priority; delete that file to go back. When previewing a rotation, confirm within 15 seconds or the previous orientation returns.
- **Browser** — The default package list includes Zen. **Super + W** looks for Brave. Install Brave separately or change the browser binding in [keybinds.lua](config/hypr/keybinds.lua).
- **Git identity** — Replace the name and email in `home/.gitconfig` with your own, or move that file out of `home/` to keep your existing Git configuration.

### 3. Run the installer

```bash
./install.sh
```

<details>
<summary>Installation options</summary>

| Option | Effect |
| --- | --- |
| `--configs-only` | Link the configuration files and cursor theme without installing packages. |
| `--full` | Also install the full [pacman](packages/explicit-pacman.txt) and [AUR](packages/explicit-aur.txt) package snapshots, including software unrelated to the desktop. |
| `--yes` | Skip confirmation prompts. |

</details>

### 4. Start the desktop

Log out and select **Hyprland (UWSM)** at login. Liquid Glass starts with the session. Add your own images to `~/Pictures/Wallpapers` and press **Super + Shift + W** to choose one. Each theme brings its own light and dark wallpaper.

Press **Super + Shift + T** and choose a theme. Every theme keeps the menu bar and dock shown above. Open a terminal with **Super + Return**, then Dolphin with **Super + E**. Press **Super + Shift + M** to try Stage Manager.

## Keybindings

**Super** is the Windows or Meta key. Browse shortcuts in Control Center or edit the [keybindings file](config/hypr/keybinds.lua).

| Shortcut | Action |
| --- | --- |
| **Super + Space** | Open Spotlight |
| **Super + V** | Open clipboard history |
| **Super + Shift + M** | Toggle Stage Manager |
| **Super + Shift + T** | Open the theme switcher |
| **Super + I** | Open Control Center |
| **Super + Return** | Open Alacritty |
| **Super + E** | Open Dolphin |
| **Super + 1–9** | Switch to a numbered workspace |
| **Super + Shift + 1–9** | Move the focused window to a workspace |
| **Super + Q** | Close the focused window |
| **Super + L** | Lock the session |

<details>
<summary>Windows, workspaces and gestures</summary>

| Shortcut | Action |
| --- | --- |
| Super + Arrow keys | Move focus |
| Super + Shift + Arrow keys | Move a window |
| Alt + Tab or Super + Tab | Cycle windows. With Stage Manager on, hold the modifier to keep the switcher open |
| Super + Left drag / Right drag | Move / resize a window |
| Super + Alt + Space | Toggle floating mode |
| Super + F / Super + D | Toggle fullscreen / maximize |
| Super + J | Toggle split direction |
| Super + Escape | Start Hyprland's window kill tool |
| Super + Minus / Plus | Zoom out / in |
| Super + Ctrl + Left / Right or Super + Scroll | Switch to the previous / next workspace |
| Super + Ctrl + Down | Open an empty workspace on this monitor |
| Super + Shift + S | Toggle the scratchpad |
| Super + Ctrl + S | Send a window to the scratchpad |
| Four-finger horizontal swipe | Switch workspaces |
| Three-finger swipe down / up / left | Close / toggle fullscreen / toggle floating mode |

</details>

<details>
<summary>Apps, capture and session controls</summary>

| Shortcut | Action |
| --- | --- |
| Super + W | Focus an open Brave window or launch Brave |
| Super + T / Super + C | Open GNOME Text Editor / Calculator |
| Super + Shift + Space | Toggle the command palette |
| Super + Period | Open the Rofi emoji picker |
| Super + X | Open the volume mixer |
| Super + Z | Toggle window opacity |
| Ctrl + Shift + Escape | Open btop |
| Super + S or Print | Copy a selected region to the clipboard |
| Super + Print | Copy the active monitor to the clipboard |
| Super + P | Pick a color with hyprpicker |
| Super + Shift + W | Choose a wallpaper |
| Super + Shift + T | Open the theme switcher |
| Super + A | Recall the last notification with dunst |
| Super + Shift + L | Preview the screensaver |
| Super + Alt + C | Open the power menu |

The media keys control playback, volume, microphone mute and brightness.

</details>

## Customize

Press **Super + Shift + T** to open the theme picker. The active theme opens in the center. The check mark identifies the applied theme while you browse.

| Action | Controls |
| --- | --- |
| Browse themes | Scroll, drag, use **←** and **→**, or press **J** for next and **K** for previous |
| Jump forward or back a page | **D** / **U** or **Page Down** / **Page Up** |
| Apply the highlighted theme and its wallpaper | Click a card or press **Enter** or **Space** |
| Switch to light, dark or automatic mode | **L**, **Shift + D** or **A**. Auto uses light mode from 07:00 to 19:00. |
| Choose an accent | Click a swatch below the strip. This applies the highlighted theme and turns off dynamic color. |
| Close the picker | **Esc** or click the backdrop |

Mode and accent changes take effect immediately and stay in place when you close the picker.

A theme sets the glass, its corner shape, the wallpaper and window borders, and recolors Alacritty, kitty, btop, cava, rofi, dunst, GTK and Qt apps, Zed ("Liquid Glass" theme) and Neovim. Light and dark also reach browsers and other apps that follow the desktop setting. Terminals and editors change while open; GTK apps pick up new colors when they start. **Material You** takes its accent from the wallpaper.

The Appearance card previews the active theme and a shortcut to another preset. Choose **View all** to browse the full collection, including Catppuccin, Copper Dunes, Everforest, Nord, Plum Orbit, Tidal Glass and Tokyo Night. Each includes separate [day and night photographs](config/quickshell/liquid-glass/themes/photo-sources.md).

**Control Center → Appearance** changes the accent color, typography, corner shape and motion. Super + Shift + W still opens the wallpaper picker if you want a different image.

| To change | Start here |
| --- | --- |
| Themes and color palettes | [Theme presets](config/quickshell/liquid-glass/themes/presets) and [default wallpapers](config/quickshell/liquid-glass/themes/wallpapers) |
| Menu bar, launcher or dock | [Liquid Glass developer overview](config/quickshell/liquid-glass/README.md) |
| Monitor layout, gestures or startup apps | [Hyprland configuration](config/hypr/hyprland.lua) |
| Window behavior and layer effects | [Window rules](config/hypr/rules.lua) |
| Terminal and shell | [Alacritty](config/alacritty) · [Zsh](home/.zshrc) · [Powerlevel10k](home/.p10k.zsh) |
| Icons and cursor | [Madara-Kunai cursor theme](share/icons/Madara-Kunai) |

## Troubleshooting

**The menu bar or dock is missing.** Check the selected preset first. Inside Hyprland, run `qs list -a`. If Liquid Glass is absent, start it with `qs -c liquid-glass -d`. The `-d` flag lets you close the terminal without stopping the shell.

**Stage Manager shows an icon or no strip.** Open two different apps on the same numbered workspace and leave fullscreen. Window previews require a version of `grim` with the `-T` option. Check `grim -h` and see the [recovery guide](docs/stage-manager.md#commands-and-recovery) if windows remain hidden.

**A shortcut changed but still runs the old action.** Run `hyprctl reload` after editing the Lua bindings.

---

Built on [43PR's Hyprland configuration](https://github.com/43PR/dotfiles). Read the [latest release notes](https://github.com/cHANGTEEZY/cachyos-dotfiles/releases/latest) or [report an issue](https://github.com/cHANGTEEZY/cachyos-dotfiles/issues).
