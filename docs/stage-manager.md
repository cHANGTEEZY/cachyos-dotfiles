# Stage Manager

Stage Manager keeps one app group in view on a numbered Hyprland workspace. A centered strip of tilted previews on the left lets you switch groups. Windows from the same app stay together.

## First use

1. Open a browser and a terminal on workspace 2. Focus the terminal.
2. Press **Super + Shift + M** or click the stacked cards beside the workspace indicators. The browser moves into the preview strip.
3. Click the browser preview. The browser receives keyboard focus and the pointer stays over the strip. You can also choose an app from the dock, or hold **Alt** and press **Tab**. The switcher stays open while Alt is held, even after Tab is released. Release Alt to switch to the highlighted window. Shift reverses the cycle. Escape cancels.
4. Toggle Stage Manager off. Both apps return to workspace 2.

If the browser has two windows, selecting its card brings both back. Choosing a running app from a different workspace in the dock takes you to that workspace. Pinned windows stay in place.

## Requirements and behavior

Use the [repository installation](../README.md#install) with Hyprland's Lua configuration, Python 3, and a Quickshell build compatible with the installed Qt libraries. The shell uses the Hyprland and Wayland modules. Choose **Current** or **Editorial Mono** in Control Center (**Super + I**) for a layout with the dock and menu bar.

- The strip appears on the focused monitor when another app group is available. It hides for fullscreen windows, special workspaces and the screensaver.
- **Alt + Tab** and **Super + Tab** open a switcher of the windows on the current Stage Manager workspace, including parked windows. The switcher stays open while the modifier is held and switches when it is released. Without Stage Manager they keep Hyprland's usual window cycle.
- Hovering a preview brings it forward. The shell's reduced motion setting shortens transitions to zero.
- The menu bar skips special workspaces. A workspace with no visible, mapped windows has no active highlight.
- Stage Manager starts disabled after a shell restart. Toggling it off restores workspace membership. Hyprland controls the resulting tile layout.

## Commands and recovery

Run these commands as your desktop user inside the Hyprland session. Each command acts independently.

| Task | Command |
| --- | --- |
| Start Liquid Glass if the menu bar and dock are missing | `qs -c liquid-glass -d` |
| Enable Stage Manager | `qs -c liquid-glass ipc call stagemanager enable` |
| Toggle it | `qs -c liquid-glass ipc call stagemanager toggle` |
| Restore parked windows | `qs -c liquid-glass ipc call stagemanager disable` |
| Open or advance the Alt+Tab switcher | `qs -c liquid-glass ipc call stagemanager alttab` |
| Commit the Alt+Tab switcher | `qs -c liquid-glass ipc call stagemanager alttabcommit` |
| List shell instances | `qs list -a` |
| Read an instance log | `qs log -i INSTANCE_ID` |

**No strip appears.** Check that two different apps are open on the same numbered workspace. Leave fullscreen and close any special workspace. If the menu button works but the shortcut does not, reload the updated bindings with `hyprctl reload`.

**A preview shows an icon.** Each card shows a snapshot of the parked window, refreshed while the strip is open. When a snapshot is not ready yet, the card shows the app icon or initial. The preview process runs separately from the menu bar and dock. If it exits unexpectedly, the controller restarts it in icon mode and keeps Stage Manager running.

**A window is missing after a crash.** Start Liquid Glass again. The controller checks `special:stagemanager` on startup and restores parked windows using the local `stagemanager.json` file. Keep that file until recovery finishes. Avoid assigning other shortcuts or rules to this reserved workspace.

## Maintenance

The [QML service](../config/quickshell/liquid-glass/services/StageManager.qml) forwards desktop events to the [Python controller](../config/quickshell/liquid-glass/scripts/stage_manager.py). The controller saves workspace destinations before parking windows, writes window snapshots with `grim`, and sends the [preview process](../config/quickshell/liquid-glass/stagemanager/shell.qml) app metadata. The repository excludes per-session window addresses.

Run the tests from the repository root with Python 3 and Lua on the executable search path.

```sh
python3 -m unittest discover -s config/quickshell/liquid-glass/scripts -p 'test_stage_manager.py' -v
```

These tests use simulated window lists and a Lua dispatcher stub. For a desktop check, repeat the first-use example, move the active window to another workspace, then close the last window on that workspace. Verify that the empty workspace loses its highlight, the pointer stays put during preview clicks and disabling Stage Manager restores the remaining windows.
