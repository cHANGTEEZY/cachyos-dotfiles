import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../components"
import "../services"
import "../themes"

// Workspace row: a dim tick per workspace and one lit bar that flows
// between them. The bar is a LiquidSpan, so switching from 01 to 05 stretches
// it toward the target and its tail catches up, rather than the old per-slot
// width morph that made neighbours jump.
//
// Scoped to a single monitor so each screen's bar shows only the workspaces
// that actually live on it, instead of a global list. How many are shown is
// the Control Center's "Workspaces shown in the bar" setting.
Item {
    id: root

    property var screen: null
    // Color of the dim tick for each workspace. The menu bar has no
    // background, so it passes a color that shows on any wallpaper.
    property color tickColor: Material3.surfaceContainerHighest

    FileView {
        id: barConfigFile
        path: Quickshell.shellPath("barconfig.json")
        // Missing until the first save; defaults apply.
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        adapter: JsonAdapter {
            id: barConfig
            property int workspaceCount: 5
        }
    }
    readonly property var monitor: root.screen ? Hyprland.monitorFor(root.screen) : null

    readonly property var ownWorkspaces: {
        const mon = root.monitor
        if (!mon) return []
        const all = Hyprland.workspaces ? Hyprland.workspaces.values : []
        // Special workspaces (including the parking area) never occupy a slot.
        const list = all.filter(ws => ws.monitor === mon && ws.name !== "special"
                                && !ws.name.startsWith("special:") && ws.id !== -99)
                        .sort((a, b) => a.id - b.id)
        const focus = list.indexOf(mon.activeWorkspace)
        const first = Math.max(0, focus - barConfig.workspaceCount + 1)
        return list.slice(first, first + barConfig.workspaceCount)
    }

    readonly property int slotWidth: 18
    readonly property int slotSpacing: 4
    readonly property int activeIndex: {
        const ws = root.monitor?.activeWorkspace
        const index = root.ownWorkspaces.indexOf(ws)
        if (index < 0) return -1
        // Only real, mapped windows count. Saved destinations may outlive
        // windows and are deliberately excluded from the bar.
        const snapshot = StageManager.state
        const occupied = snapshot && ws.id > 0
            ? snapshot.occupied.includes(ws.name)
            : ws.toplevels.values.some(t => t.workspace === ws
                && t.lastIpcObject?.mapped !== false && !t.lastIpcObject?.hidden
                && t.lastIpcObject?.class !== "org.changteezy.screensaver")
        return occupied ? index : -1
    }

    implicitWidth: row.implicitWidth
    implicitHeight: 22

    Row {
        id: row
        anchors.centerIn: parent
        spacing: root.slotSpacing

        Repeater {
            model: root.ownWorkspaces

            delegate: Item {
                id: slot
                required property HyprlandWorkspace modelData

                width: root.slotWidth
                height: 10

                Rectangle {
                    anchors.centerIn: parent
                    width: 7
                    height: 4
                    radius: Math.min(2, Material3.shapeXS)
                    color: slot.modelData.urgent ? Material3.error : root.tickColor
                    Behavior on color { ColorAnimation { duration: Material3.durationMedium } }
                }

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const ws = slot.modelData
                        const target = ws.id > 0 ? String(ws.id) : JSON.stringify("name:" + ws.name)
                        Hyprland.dispatch("hl.dsp.focus({ workspace = " + target + " })")
                    }
                }
            }
        }
    }

    LiquidSpan {
        id: span
        from: row.x + Math.max(0, root.activeIndex) * (root.slotWidth + root.slotSpacing) + 1
        to: from + root.slotWidth - 2
    }

    Item {
        id: indicator
        visible: root.activeIndex >= 0
        x: span.a
        width: span.b - span.a
        height: 4
        anchors.verticalCenter: parent.verticalCenter

        Glow {
            anchors.fill: parent
            color: Material3.primary
            cornerRadius: 0
            spread: 5
            strength: 0.18
        }
        Rectangle {
            anchors.fill: parent
            radius: Math.min(2, Material3.shapeXS)
            color: Material3.primary
            Behavior on color { ColorAnimation { duration: Material3.durationMedium } }
        }
    }
}
