import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../services"
import "../themes"

// Click-through overlay that lights the edges of every app window on this
// screen's active workspace, with the same shader the shell's own panels use
// (components/chromeedge.frag), so app windows and panels share one light. Window geometry comes from
// Hyprland IPC, so each streak glides to its window on a spring; that both
// matches the shell's motion and hides the IPC's few-frame lag.
PanelWindow {
    id: root

    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell-edgelight"
    // Empty input region: every click and hover goes to the windows below.
    mask: Region {}

    readonly property HyprlandMonitor monitor: Hyprland.monitorFor(screen)
    readonly property HyprlandWorkspace workspace: monitor ? monitor.activeWorkspace : null

    // Always mapped, so this surface is created before the dock and stays
    // beneath it: layer surfaces on the same layer stack in the order they
    // appear, and unmapping/remapping would put it back on top of the dock.
    // When there is nothing to light (no workspace yet, or a fullscreen
    // window) the streaks are hidden instead.
    readonly property bool active: workspace !== null && !workspace.hasFullscreen

    // Windows here, with geometry, in back-to-front order: tiled first, then
    // floating by focus recency (Hyprland raises a floating window on focus).
    readonly property var windows: {
        const ws = workspace
        if (!ws || !monitor) return []
        const out = []
        for (const t of Hyprland.toplevels.values) {
            const o = t.lastIpcObject
            if (t.workspace !== ws || !o || !o.at || !o.mapped || o.hidden) continue
            out.push(t)
        }
        out.sort((a, b) => {
            const fa = a.lastIpcObject.floating ? 1 : 0, fb = b.lastIpcObject.floating ? 1 : 0
            if (fa !== fb) return fa - fb
            return b.lastIpcObject.focusHistoryID - a.lastIpcObject.focusHistoryID
        })
        return out
    }

    // IPC geometry is only as fresh as the last refresh: refresh on every
    // Hyprland event, and poll while visible to catch drags and resizes,
    // which emit no events of their own.
    Connections {
        target: Hyprland
        function onRawEvent() { refreshDebounce.restart() }
    }
    Timer { id: refreshDebounce; interval: 16; onTriggered: Hyprland.refreshToplevels() }
    Timer { interval: 120; running: root.active; repeat: true; onTriggered: Hyprland.refreshToplevels() }

    // Fade the whole layer across workspace switches, which Hyprland animates
    // while the geometry here changes in one step.
    property real switchFade: 1
    onWorkspaceChanged: { switchFade = 0; fadeIn.restart() }
    NumberAnimation { id: fadeIn; target: root; property: "switchFade"; to: 1; duration: 420; easing.type: Easing.OutCubic }

    Repeater {
        model: ScriptModel { values: root.active ? root.windows : [] }

        delegate: Item {
            id: win
            required property HyprlandToplevel modelData
            required property int index
            readonly property var ipc: modelData.lastIpcObject
            readonly property int margin: 12
            readonly property bool focused: modelData.activated

            // Window rect in this layer's coordinates.
            readonly property real wx: ipc.at[0] - (root.monitor ? root.monitor.x : 0)
            readonly property real wy: ipc.at[1] - (root.monitor ? root.monitor.y : 0)
            x: wx - margin
            y: wy - margin
            width: ipc.size[0] + 2 * margin
            height: ipc.size[1] + 2 * margin
            Behavior on x { SpringAnimation { spring: 6; damping: 0.55; epsilon: 0.25 } }
            Behavior on y { SpringAnimation { spring: 6; damping: 0.55; epsilon: 0.25 } }
            Behavior on width { SpringAnimation { spring: 6; damping: 0.55; epsilon: 0.25 } }
            Behavior on height { SpringAnimation { spring: 6; damping: 0.55; epsilon: 0.25 } }

            opacity: 0
            Behavior on opacity { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }

            // Rects of the windows drawn above this one, in this item's
            // coordinates, so their area hides this window's light.
            function occluder(i) {
                const above = root.windows.slice(win.index + 1)
                if (i >= above.length) return Qt.vector4d(0, 0, 0, 0)
                const o = above[i].lastIpcObject
                const mx = root.monitor ? root.monitor.x : 0, my = root.monitor ? root.monitor.y : 0
                return Qt.vector4d(o.at[0] - mx - win.x - 1, o.at[1] - my - win.y - 1, o.size[0] + 2, o.size[1] + 2)
            }

            // On the focused window the light points from its centre toward
            // the cursor, in the same size-normalised angle the shader uses,
            // and glides there on a spring, the short way round. Other
            // windows keep a still light at the top-left. Gaining focus sends
            // a glint once around the rim.
            readonly property real cursorAngle: Math.atan2(
                (CursorPos.x - (ipc.at[0] + ipc.size[0] / 2)) / Math.max(1, ipc.size[0] / 2),
                -(CursorPos.y - (ipc.at[1] + ipc.size[1] / 2)) / Math.max(1, ipc.size[1] / 2))
            property real _target: -Math.PI / 4
            property real lightAngle: -Math.PI / 4
            Behavior on lightAngle {
                enabled: !Material3.reduceMotion
                SpringAnimation { spring: 3.0; damping: 0.32; epsilon: 0.002 }
            }
            function _aim(a) {
                let d = (a - _target) % (2 * Math.PI)
                if (d > Math.PI) d -= 2 * Math.PI
                if (d < -Math.PI) d += 2 * Math.PI
                _target += d
                lightAngle = _target
            }
            onCursorAngleChanged: if (focused) _aim(cursorAngle)
            Component.onCompleted: { opacity = 1; _aim(focused ? cursorAngle : -Math.PI / 4) }
            onFocusedChanged: {
                if (!focused) { _aim(-Math.PI / 4); return }
                _aim(cursorAngle)
                if (!Material3.reduceMotion) {
                    _target += 2 * Math.PI
                    lightAngle = _target
                }
            }

            ShaderEffect {
                anchors.fill: parent
                opacity: root.switchFade
                fragmentShader: Qt.resolvedUrl("../components/chromeedge.frag.qsb")
                property vector2d itemSize: Qt.vector2d(width, height)
                property vector2d rectPos: Qt.vector2d(win.margin, win.margin)
                property vector2d rectSize: Qt.vector2d(width - 2 * win.margin, height - 2 * win.margin)
                property vector4d radii: Qt.vector4d(Material3.shapeLG, Material3.shapeLG,
                                                     Material3.shapeLG, Material3.shapeLG)
                // Rim centred on the window's edge, over Hyprland's hairline.
                property real edgeOffset: 0
                property real bandScale: 1
                property real echo: Material3.darkMode ? 1 : 0.4
                property real bloomOut: Material3.darkMode ? 1 : 0
                property real angle: win.lightAngle
                property real intensity: (win.focused ? 0.78 : 0.3) * (Material3.darkMode ? 1 : 0.55)
                Behavior on intensity { NumberAnimation { duration: Material3.durationLong; easing.type: Easing.OutCubic } }
                property vector4d occ0: win.occluder(0)
                property vector4d occ1: win.occluder(1)
                property vector4d occ2: win.occluder(2)
                property vector4d occ3: win.occluder(3)
            }
        }
    }
}
