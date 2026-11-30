import QtQuick
import "../../components"
import "../../themes"

// A small button for a settings section that has no card of its own: icon,
// name and a short hint. Clicking opens the section.
Rectangle {
    id: root
    property string iconName
    property string label
    property string hint
    signal tapped()

    implicitHeight: 66
    radius: 16
    color: Material3.withAlpha(Material3.on.surface, Material3.darkMode ? 0.05 : 0.035)
    border.width: 1
    border.color: Material3.withAlpha(Material3.on.surface, 0.07)

    Row {
        anchors.left: parent.left; anchors.leftMargin: 14
        anchors.right: parent.right; anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        spacing: 11
        Icon { name: root.iconName; size: 18; anchors.verticalCenter: parent.verticalCenter }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 30
            spacing: 1
            Text { text: root.label; color: Material3.on.surface
                   font.family: Material3.fontFamily; font.pixelSize: Material3.bodySize + 1 }
            Text { width: parent.width; text: root.hint; elide: Text.ElideRight; color: Material3.on.surfaceVariant
                   font.family: Material3.fontFamily; font.pixelSize: Material3.labelSize + 1 }
        }
    }
    StateLayer { radius: root.radius; color: Material3.on.surface; onTapped: root.tapped() }
    ChromeEdge { radius: root.radius; restIntensity: 0.22 }
}
