import QtQuick
import "../components"
import "../themes"

// Small M3 "assist chip" showing a glyph + live value — used for the
// system-stats row (CPU / memory / network).
Item {
    id: root

    property string iconName: "circle"
    property string value: "--"

    implicitWidth: row.implicitWidth + 28
    implicitHeight: 36

    Surface {
        anchors.fill: parent
        radius: Material3.shapeFull
        restColor: Material3.surfaceContainerHigh

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 8

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: root.iconName
                size: 16
                color: Material3.tertiary
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.value
                color: Material3.on.surfaceVariant
                font.family: Material3.fontFamilyMono
                font.pixelSize: Material3.labelSize
            }
        }
    }
}
