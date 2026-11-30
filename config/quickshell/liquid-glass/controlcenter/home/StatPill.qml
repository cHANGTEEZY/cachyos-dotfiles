import QtQuick
import "../../components"
import "../../themes"

// A compact status pill for the top of the home: icon, name, live value.
// Clicking it opens its section.
Rectangle {
    id: root
    property string iconName
    property string label
    property string value
    property bool on: true
    signal tapped()

    implicitHeight: 60
    radius: 18
    color: Material3.withAlpha(Material3.on.surface, on ? 0.085 : 0.045)
    border.width: 1
    border.color: Material3.withAlpha(Material3.on.surface, 0.08)
    Behavior on color { ColorAnimation { duration: Material3.durationMedium } }

    Row {
        anchors.left: parent.left; anchors.leftMargin: 16
        anchors.right: parent.right; anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 12
        Rectangle {
            width: 34; height: 34; radius: 17
            anchors.verticalCenter: parent.verticalCenter
            color: Material3.withAlpha(Material3.on.surface, root.on ? 0.12 : 0.06)
            Icon { anchors.centerIn: parent; name: root.iconName; size: 17
                   color: root.on ? Material3.on.surface : Material3.on.surfaceVariant }
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 46
            spacing: 1
            Text { text: root.label; color: Material3.on.surfaceVariant
                   font.family: Material3.fontFamily; font.pixelSize: Material3.labelSize + 1 }
            Text { width: parent.width; text: root.value; elide: Text.ElideRight; color: Material3.on.surface
                   font.family: Material3.fontFamily; font.pixelSize: Material3.bodySize + 2 }
        }
    }
    StateLayer { radius: root.radius; color: Material3.on.surface; onTapped: root.tapped() }
    ChromeEdge { radius: root.radius; restIntensity: 0.3 }
}
