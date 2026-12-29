import QtQuick
import Quickshell
import "bar"
import "shade"
import "notifications"
import "launcher"
import "osd"
import "dock"
import "themes"

ShellRoot {
    // Volume toast — single instance that follows the focused monitor,
    // like the launcher, so it appears once on the screen you're using.
    VolumeOsd {}

    // One launcher for the whole session, not one per screen: it is modal and
    // takes exclusive keyboard focus, so a second instance would be fighting
    // the first for input. It is also the clipboard history. Toggled over
    // IPC — see the SUPER+SPACE and SUPER+V binds in hypr/keybinds.lua.
    Launcher { id: launcher }

    // Stage Manager Alt+Tab HUD. Hyprland keeps Alt/Tab in a submap while
    // the modifier is held, then commits the highlighted window on release.
    AltTab {}

    // Super+Shift+T. Applies the preset and that theme's default wallpaper.
    ThemeSwitcher {}
    DynamicAccent {}
    Component.onCompleted: Material3.leader = true


    // One Bar + Shade pair per physical screen — PanelWindows default to a
    // single screen if `screen` isn't bound, which is why the bar previously
    // only ever rendered on one monitor (and at that monitor's dimensions).
    Variants {
        model: Quickshell.screens

        delegate: Item {
            id: pairRoot
            required property ShellScreen modelData

            // Editorial (chrome-edge) themes get the dock: a capsule at the
            // bottom that opens into the panel. Others keep the bar + shade.
            LazyLoader {
                active: Material3.chromeEdges
                component: Item {
                    Dock { screen: pairRoot.modelData }
                    MacBar {
                        screen: pairRoot.modelData
                        onSpotlightRequested: launcher.toggle()
                    }
                }
            }
            LazyLoader {
                active: !Material3.chromeEdges
                component: Item {
                    Bar {
                        id: bar
                        screen: pairRoot.modelData
                        shadeOpen: shade.openTarget
                        onToggleShade: shade.toggle()

                        // Both the live progress and the active flag arrive together
                        // here, so there's no property-change-ordering race between
                        // them (the previous pulling/pullProgress relay had one).
                        onShadeDrag: (progress, active) => {
                            if (active) {
                                shade.dragging = true
                                shade.liveProgress = progress
                            } else {
                                shade.liveProgress = progress
                                shade.settle(progress > 0.4)
                            }
                        }
                    }

                    Shade {
                        id: shade
                        screen: pairRoot.modelData
                    }
                }
            }

            // Editorial themes: one headline-style slip at the top centre.
            LazyLoader {
                active: Material3.chromeEdges
                component: EditorialPopup { screen: pairRoot.modelData }
            }
            LazyLoader {
                active: !Material3.chromeEdges
                component: NotificationPopup { screen: pairRoot.modelData }
            }
        }
    }
}
