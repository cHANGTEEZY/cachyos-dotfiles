import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import "components"
import "services"
import "themes"

// macOS-style Alt+Tab HUD for Stage Manager. Hyprland keeps the keyboard in
// a submap while Alt is held, so this overlay only draws the choice. The
// window itself changes when Alt is released.
PanelWindow {
    id: overlay

    readonly property bool opened: StageManager.switcherOpen
    readonly property var windows: StageManager.switcherWindows
    readonly property int selected: StageManager.switcherIndex
    readonly property int tile: 92
    readonly property int gap: 10

    function focusedScreen() {
        const mon = Hyprland.focusedMonitor
        if (!mon) return null
        const screens = Quickshell.screens
        for (let i = 0; i < screens.length; i++)
            if (screens[i].name === mon.name) return screens[i]
        return null
    }

    function iconFor(app) {
        const entry = DesktopEntries.heuristicLookup(app) || DesktopEntries.byId(app)
        return entry && entry.icon ? Quickshell.iconPath(entry.icon, true) : ""
    }

    function labelFor(app) {
        const entry = DesktopEntries.heuristicLookup(app) || DesktopEntries.byId(app)
        return entry && entry.name ? entry.name : app
    }

    function resetSubmap() {
        Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.submap(\"reset\")"])
    }

    property real show: opened ? 1 : 0
    Behavior on show {
        NumberAnimation { duration: Material3.durationMedium; easing.type: Easing.OutCubic }
    }

    onOpenedChanged: {
        if (!opened) return
        const target = overlay.focusedScreen()
        if (target) overlay.screen = target
    }

    visible: show > 0.01
    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-alttab"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: {
            StageManager.cancelSwitcher()
            overlay.resetSubmap()
        }
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(overlay.width - 80, Math.max(320, row.implicitWidth + 36))
        height: 168
        radius: Material3.glassRadius(22)
        color: Material3.glassTint
        border.width: 1
        border.color: Material3.glassBorder
        opacity: overlay.show
        scale: 0.96 + 0.04 * overlay.show

        Glass { screen: overlay.screen; follow: overlay.show }

        MouseArea { anchors.fill: parent }

        Column {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 10

            Flickable {
                id: flick
                width: parent.width
                height: overlay.tile
                contentWidth: row.implicitWidth
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                readonly property real selectedX: overlay.selected * (overlay.tile + overlay.gap)
                onSelectedXChanged: {
                    const view = flick.width
                    if (selectedX < contentX) contentX = selectedX
                    else if (selectedX + overlay.tile > contentX + view)
                        contentX = selectedX + overlay.tile - view
                }

                Row {
                    id: row
                    spacing: overlay.gap
                    Repeater {
                        model: overlay.windows
                        delegate: Item {
                            id: tile
                            required property var modelData
                            required property int index
                            width: overlay.tile
                            height: overlay.tile
                            readonly property bool active: tile.index === overlay.selected
                            readonly property string icon: overlay.iconFor(modelData.app)

                            Rectangle {
                                anchors.fill: parent
                                radius: Material3.glassRadius(16)
                                color: Material3.glassFill(tile.active ? 0.16 : 0.05)
                                border.width: tile.active ? 2 : 1
                                border.color: tile.active ? Material3.primary : Material3.glassFill(0.25)
                            }
                            Image {
                                anchors.centerIn: parent
                                width: 48
                                height: 48
                                source: tile.icon
                                sourceSize: Qt.size(96, 96)
                                visible: tile.icon !== ""
                                mipmap: true
                                smooth: true
                            }
                            Text {
                                anchors.centerIn: parent
                                visible: tile.icon === ""
                                text: overlay.labelFor(tile.modelData.app).slice(0, 1).toUpperCase()
                                color: Material3.glassInk
                                font.pixelSize: 28
                                font.family: Material3.fontFamily
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    StageManager.chooseSwitcher(tile.index)
                                    overlay.resetSubmap()
                                }
                            }
                        }
                    }
                }
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                color: Material3.glassInk
                font.family: Material3.fontFamily
                font.pixelSize: 14
                font.weight: Font.Medium
                text: {
                    const win = StageManager.switcherWindow
                    if (!win) return ""
                    const name = overlay.labelFor(win.app)
                    return win.title && win.title !== name ? name + "  ·  " + win.title : name
                }
            }
        }
    }
}
