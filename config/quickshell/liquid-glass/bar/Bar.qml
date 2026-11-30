import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import "../components"
import "../themes"

// Slim status bar, rendered as a floating 70%-wide dock (mirrors the shade
// card's shape language: square top corners flush with the screen edge, a
// small bevel on the bottom ones). Styled "neon noir": near-black panel,
// hairline amber rule along the free edge, and bracket ticks at each end so
// the dock reads as a cut HUD panel. The whole dock surface is a
// pull handle for the quick-settings shade — drag down anywhere on it to
// rubber-band the shade open (symmetrically, drag up while open to close);
// the status cluster additionally offers a dedicated tap-to-toggle target.
PanelWindow {
    id: bar

    property bool shadeOpen: false

    // Shared config — written by the Control Center's Bar & Widgets section
    // and watched here so edits apply live, no restart needed (the
    // "apply & reload" pattern: CC writes the JSON, this FileView's
    // `watchChanges` + `onFileChanged: reload()` picks it up reactively).
    FileView {
        id: barConfigFile
        path: Quickshell.shellPath("barconfig.json")
        // Missing until the first save; defaults apply.
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        adapter: JsonAdapter {
            id: barConfig
            property string position: "top"
            property real height: 40
            property real opacity: 1.0
            property JsonObject modules: JsonObject {
                property bool workspaces: true
                property bool clock: true
                property bool windowTitle: true
                property bool date: true
                property bool statusCluster: true
                property bool cpu: true
            }
        }
    }

    readonly property real barHeight: barConfig.height
    readonly property real dockWidthFraction: 0.7
    // Chrome-edge themes get the editorial bar: a floating glass strip with
    // hairline-divided cells. Others keep the HUD dock.
    readonly property bool editorial: Material3.chromeEdges
    readonly property int floatGap: 6
    readonly property bool barOnTop: barConfig.position !== "bottom"

    // Cell divider for the editorial layout. Inline components must live at
    // the top level of the file, not inside the Component that uses them.
    component Hairline: Rectangle {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        width: 1
        height: 16
        color: Material3.outlineVariant
    }

    signal toggleShade()
    // Emitted continuously while dragging (active: true, with live progress)
    // and once more on release (active: false, with the final progress) —
    // both values always travel together so the receiver never has to
    // reassemble them from separately-ordered property changes.
    signal shadeDrag(real progress, bool active)

    implicitHeight: barHeight

    anchors.top: bar.barOnTop
    anchors.bottom: !bar.barOnTop
    anchors.left: true
    anchors.right: true

    exclusionMode: ExclusionMode.Auto
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-bar"

    color: "transparent"

    PwObjectTracker { objects: [Pipewire.defaultAudioSink] }

    // ── Floating dock surface ────────────────────────────────────
    Rectangle {
        id: dock
        // Positioned with `y` rather than a toggled top/bottom anchor pair.
        // Flipping an anchor by binding the other side to `undefined` does
        // not reliably clear it at runtime: both ends end up anchored, which
        // overrides the explicit height and stretches the element across the
        // dock. Harmless here, but see `edge` below — there it was painting
        // the entire bar in the accent colour until the shell restarted.
        y: bar.editorial
            ? (bar.barOnTop ? bar.floatGap : parent.height - height - bar.floatGap)
            : (bar.barOnTop ? 0 : parent.height - height)
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width * (bar.editorial ? 0.65 : bar.dockWidthFraction)
        height: bar.editorial ? bar.barHeight - bar.floatGap - 2 : bar.barHeight
        // Editorial: tinted glass. Hyprland blurs what's behind it (layer
        // rule for "quickshell-bar" in hypr/modules/windowrules.lua).
        color: bar.editorial ? Material3.withAlpha(Material3.surfaceContainer, 0.62) : Material3.surfaceContainer
        opacity: barConfig.opacity

        topLeftRadius: bar.editorial || !bar.barOnTop ? Material3.shapeLG : 0
        topRightRadius: bar.editorial || !bar.barOnTop ? Material3.shapeLG : 0
        bottomLeftRadius: bar.editorial || bar.barOnTop ? Material3.shapeLG : 0
        bottomRightRadius: bar.editorial || bar.barOnTop ? Material3.shapeLG : 0

        // The editorial bar is itself a pane of glass, so its edge keeps a
        // little light on even at rest.
        ChromeEdge {
            visible: bar.editorial
            radius: Material3.shapeLG
            restIntensity: 0.38
            hoverIntensity: 0.7
            bandScale: 0.6
        }

        Behavior on color {
            ColorAnimation { duration: Material3.durationMedium; easing.type: Easing.OutCubic }
        }

        // ── Neon edge ────────────────────────────────────────────
        // A lit hairline along whichever edge faces the desktop (bottom when
        // the bar is on top, and vice versa). This is the single strongest
        // cue in the whole look, so it gets a real glow rather than a tint.
        Glow {
            visible: !bar.editorial
            anchors.fill: edge
            color: Material3.primary
            cornerRadius: 0
            spread: 5
            strength: 0.12
        }

        Rectangle {
            id: edge
            visible: !bar.editorial
            height: 1
            color: Material3.primary
            anchors.left: parent.left
            anchors.right: parent.right
            // Stops short of each end so the corner brackets terminate the
            // rule instead of being painted over by it.
            anchors.leftMargin: 13
            anchors.rightMargin: 13
            // `y`, not a toggled anchor pair — a live flip left this rule
            // anchored top *and* bottom, which beats `height: 1` and filled
            // the whole dock with Material3.primary.
            y: bar.barOnTop ? parent.height - height : 0
        }

        // ── Corner brackets ──────────────────────────────────────
        // Two L-shaped ticks that overhang the dock ends, framing it like a
        // targeting reticle. The right one is the left one mirrored, so a
        // single layout definition serves both sides.
        Repeater {
            model: bar.editorial ? 0 : 2

            Item {
                required property int index
                readonly property bool leftSide: index === 0

                width: 13
                height: 7

                // Must be an x-only Scale, not `scale: -1` — that uniform
                // form negates both axes, i.e. a 180° rotation, which kicks
                // the horizontal stroke to the opposite edge and leaves the
                // right bracket pointing the wrong way.
                transform: Scale {
                    xScale: leftSide ? 1 : -1
                    origin.x: width / 2
                }

                // `leftSide` is fixed per delegate, so these two are safe to
                // anchor; the vertical side flips at runtime and is not.
                anchors.left: leftSide ? parent.left : undefined
                anchors.right: leftSide ? undefined : parent.right
                y: bar.barOnTop ? parent.height - height : 0

                Rectangle {
                    width: parent.width
                    height: 2
                    color: Material3.tertiary
                    y: bar.barOnTop ? parent.height - height : 0
                }
                Rectangle {
                    width: 2
                    height: parent.height
                    color: Material3.tertiary
                    anchors.left: parent.left
                }
            }
        }

        // Drag-down-to-open / drag-up-to-close from anywhere on the dock.
        // CanTakeOverFromAnything lets it steal the gesture from nested tap
        // handlers (launcher, workspaces, status pill) once vertical motion
        // crosses the drag threshold — plain taps still resolve normally.
        DragHandler {
            id: pullDrag
            target: null
            grabPermissions: PointerHandler.CanTakeOverFromAnything
            property real startY: 0
            property real _progress: bar.shadeOpen ? 1 : 0

            onActiveChanged: {
                _progress = bar.shadeOpen ? 1 : 0
                if (active) {
                    startY = centroid.position.y
                    bar.shadeDrag(_progress, true)
                } else {
                    bar.shadeDrag(_progress, false)
                }
            }
            onCentroidChanged: {
                if (active) {
                    const dy = centroid.position.y - startY
                    const base = bar.shadeOpen ? 1 : 0
                    _progress = Math.max(0, Math.min(1, base + dy / 120))
                    bar.shadeDrag(_progress, true)
                }
            }
        }

        Loader {
            anchors.fill: parent
            sourceComponent: bar.editorial ? editorialLayout : hudLayout
        }

        // ── HUD layout: launcher + workspaces | clock | status ───
        Component {
            id: hudLayout

            Item {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12

                // ── LEFT: launcher + workspaces ──────────────────────
                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    IconButton {
                        iconName: "apps"
                        diameter: 28
                        round: true
                        accent: Material3.on.surfaceVariant
                        anchors.verticalCenter: parent.verticalCenter
                        onClicked: Quickshell.execDetached(
                            ["qs", "ipc", "call", "launcher", "toggle"])
                    }

                    Workspaces {
                        anchors.verticalCenter: parent.verticalCenter
                        screen: bar.screen
                        visible: barConfig.modules.workspaces
                    }

                    // Separator between the workspace indicator and the readouts.
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 1
                        height: 14
                        color: Material3.outlineVariant
                        visible: barConfig.modules.workspaces && barConfig.modules.cpu
                    }

                    CpuReadout {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: barConfig.modules.cpu
                    }
                }

                // ── CENTER: clock, then window title or date ─────────
                // The second line is shared: the focused window's title takes it
                // when there is one, and the date fills it otherwise. Stacking
                // both would need a taller bar, and an empty line on an empty
                // workspace would make the clock visibly jump.
                Column {
                    anchors.centerIn: parent
                    spacing: 0

                    Clock {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: barConfig.modules.clock
                    }

                    WindowTitle {
                        id: windowTitle
                        anchors.horizontalCenter: parent.horizontalCenter
                        screen: bar.screen
                        maxWidth: dock.width * 0.4
                        visible: barConfig.modules.windowTitle && hasTitle
                    }

                    DateReadout {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: barConfig.modules.date && !windowTitle.visible
                    }
                }

                // ── RIGHT: status cluster / shade tap-toggle target ───
                StatusCluster {
                    id: cluster
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    visible: barConfig.modules.statusCluster

                    targetOpen: bar.shadeOpen

                    onTapToggle: bar.toggleShade()
                    onDragProgress: (progress, active) => bar.shadeDrag(progress, active)
                }
            }
        }

        // ── Editorial layout: one line of cells split by hairlines ─
        // Left: workspaces, then the focused window's title. Right: CPU,
        // date, time and the status cluster (which still opens the shade).
        Component {
            id: editorialLayout

            Item {
                anchors.fill: parent

                Row {
                    anchors.left: parent.left
                    anchors.leftMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 14

                    Workspaces {
                        anchors.verticalCenter: parent.verticalCenter
                        screen: bar.screen
                        visible: barConfig.modules.workspaces
                    }
                    Hairline { visible: barConfig.modules.workspaces && titleCell.visible }
                    WindowTitle {
                        id: titleCell
                        anchors.verticalCenter: parent.verticalCenter
                        screen: bar.screen
                        maxWidth: dock.width * 0.38
                        visible: barConfig.modules.windowTitle && hasTitle
                    }
                }

                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 14

                    CpuReadout {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: barConfig.modules.cpu
                    }
                    Hairline { visible: barConfig.modules.cpu && barConfig.modules.date }
                    DateReadout {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: barConfig.modules.date
                    }
                    Hairline { visible: barConfig.modules.date && barConfig.modules.clock }
                    Clock {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: barConfig.modules.clock
                    }
                    Hairline { visible: barConfig.modules.clock && barConfig.modules.statusCluster }
                    StatusCluster {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: barConfig.modules.statusCluster

                        targetOpen: bar.shadeOpen

                        onTapToggle: bar.toggleShade()
                        onDragProgress: (progress, active) => bar.shadeDrag(progress, active)
                    }
                }
            }
        }
    }
}
