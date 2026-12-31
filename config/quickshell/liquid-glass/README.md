# Liquid Glass

Hyprland starts the desktop shell with `qs -c liquid-glass`. The menu bar, dock, Spotlight, clipboard history and notifications share [shell.qml](shell.qml). To start the shell manually and detach it from the terminal, run `qs -c liquid-glass -d`.

| Entry point | Purpose |
| --- | --- |
| [ControlCenter.qml](ControlCenter.qml) | Appearance, keyboard shortcuts and desktop settings. Open with **Super + I**. |
| [stagemanager/shell.qml](stagemanager/shell.qml) | Preview strip managed by the Stage Manager controller. Toggle with **Super + Shift + M**. |
| [AltTab.qml](AltTab.qml) | Stage Manager window switcher. Hold **Alt** and press **Tab** while Stage Manager is on. |
| [ThemeSwitcher.qml](ThemeSwitcher.qml) | Theme picker. Open with **Super + Shift + T**. See the [picker controls](../../../README.md#customize) for navigation, modes and accents. Applying a theme also sets its default wallpaper. |
| [Lock.qml](Lock.qml) | Lock screen for **Super + L**. The [startup script](scripts/lock.sh) falls back to hyprlock if this interface fails to load. |

Theme presets live in [themes/presets](themes/presets). A preset holds a dark and a light scheme, terminal colors for both, a `glassRadius` and its images in [themes/wallpapers](themes/wallpapers) (`wallpaper`, `wallpaperLight`). To add a theme, copy one and edit it. [scripts/apply-theme.py](scripts/apply-theme.py) carries the active theme to other programs and lists the file each one reads. Keep runtime settings and window addresses out of version control.

[Installation and shortcuts](../../../README.md) · [Stage Manager guide](../../../docs/stage-manager.md)
