# Liquid Glass

Hyprland starts the desktop shell with `qs -c liquid-glass`. The menu bar, dock, Spotlight, clipboard history and notifications share [shell.qml](shell.qml). To start the shell manually and detach it from the terminal, run `qs -c liquid-glass -d`.

| Entry point | Purpose |
| --- | --- |
| [ControlCenter.qml](ControlCenter.qml) | Appearance, keyboard shortcuts and desktop settings. Open with **Super + I**. |
| [stagemanager/shell.qml](stagemanager/shell.qml) | Preview strip managed by the Stage Manager controller. Toggle with **Super + Shift + M**. |
| [AltTab.qml](AltTab.qml) | Stage Manager window switcher. Hold **Alt** and press **Tab** while Stage Manager is on. |
| [Lock.qml](Lock.qml) | Lock screen for **Super + L**. The [startup script](scripts/lock.sh) falls back to hyprlock if this interface fails to load. |

Theme presets live in [themes/presets](themes/presets). Keep runtime settings and window addresses out of version control.

[Installation and shortcuts](../../../README.md) · [Stage Manager guide](../../../docs/stage-manager.md)
