import QtQuick
import "../../components"
import "../../themes"

// A pill toggle used across the home (mode, power profile, focus, ...).
Rectangle {
    id: root
    property string label
    property string iconName: ""
    property bool on: false
    signal tapped()

    implicitWidth: row.implicitWidth + 24
    implicitHeight: 32
    radius: 16
    color: Material3.withAlpha(Material3.on.surface, on ? 0.16 : 0.05)
    border.width: 1
    border.color: Material3.withAlpha(Material3.on.surface, on ? 0.18 : 0.07)
    Behavior on color { ColorAnimation { duration: Material3.durationShort } }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 6
        Icon { visible: root.iconName !== ""; name: root.iconName; size: 14; anchors.verticalCenter: parent.verticalCenter
               color: root.on ? Material3.on.surface : Material3.on.surfaceVariant }
        Text { anchors.verticalCenter: parent.verticalCenter; text: root.label
               color: root.on ? Material3.on.surface : Material3.on.surfaceVariant
               font.family: Material3.fontFamily; font.pixelSize: Material3.labelSize + 1 }
    }
    StateLayer { radius: root.radius; color: Material3.on.surface; onTapped: root.tapped() }
}
