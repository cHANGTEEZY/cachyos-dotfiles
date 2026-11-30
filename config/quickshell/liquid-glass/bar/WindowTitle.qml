import QtQuick
import Quickshell
import Quickshell.Hyprland
import "../themes"

// The focused window's title, shown under the bar clock.
//
// Despite the name, this file used to render the date — the date now lives in
// DateReadout.qml and this reports what it claims to.
//
// Scoped per monitor: `Hyprland.activeToplevel` is global, so on a multi-head
// setup every bar would otherwise echo the focused window from whichever
// screen currently has focus. Here each bar shows the active window of *its*
// monitor, and blanks when that monitor's workspace is empty.
Item {
    id: root

    property var screen: null

    readonly property var monitor: root.screen ? Hyprland.monitorFor(root.screen) : null

    readonly property string title: {
        const toplevel = Hyprland.activeToplevel
        if (!toplevel || !toplevel.title) return ""
        // Only claim the title if the focused window is on this bar's monitor.
        if (root.monitor && toplevel.monitor && toplevel.monitor !== root.monitor)
            return ""
        return toplevel.title
    }

    readonly property bool hasTitle: root.title !== ""

    // Bounded so a long title can't push the bar's centre column into the
    // workspace indicator or the status cluster.
    property real maxWidth: 320

    implicitWidth: Math.min(root.maxWidth, label.implicitWidth)
    implicitHeight: label.implicitHeight

    Text {
        id: label
        width: root.width
        text: root.title
        color: Material3.on.surfaceVariant
        font.family: Material3.fontFamilyMono
        font.pixelSize: Material3.labelSize
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignHCenter

        // Cross-fade on change rather than snapping: the title updates on
        // every focus change, and an instant swap in the middle of the bar
        // catches the eye far more than the information warrants.
        Behavior on text {
            enabled: !Material3.reduceMotion
            SequentialAnimation {
                NumberAnimation {
                    target: label; property: "opacity"
                    to: 0; duration: Material3.durationShort / 2
                }
                PropertyAction { target: label; property: "text" }
                NumberAnimation {
                    target: label; property: "opacity"
                    to: 1; duration: Material3.durationShort / 2
                }
            }
        }
    }
}
