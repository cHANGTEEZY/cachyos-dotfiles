import QtQuick
import "../../components"
import "../../themes"

// Small M3 filter/assist chip — tonal pill with optional leading icon,
// togglable selected state.
Item {
    id: root

    property string text: ""
    property string iconName: ""
    property bool selected: false
    signal clicked()

    implicitWidth: row.implicitWidth + 28
    implicitHeight: 32

    Surface {
        id: surface
        anchors.fill: parent
        radius: Material3.shapeSM
        tonal: root.selected
        restColor: "transparent"
        tonalColor: Material3.secondaryContainer
        borderColorRest: root.selected ? "transparent" : Material3.outlineVariant

        StateLayer {
            anchors.fill: parent
            radius: surface.radius
            color: root.selected ? Material3.on.secondaryContainer : Material3.on.surfaceVariant
            onTapped: root.clicked()
        }

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 6

            Icon {
                visible: root.iconName !== ""
                anchors.verticalCenter: parent.verticalCenter
                name: root.iconName
                size: 16
                color: root.selected ? Material3.on.secondaryContainer : Material3.on.surfaceVariant
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.text
                color: root.selected ? Material3.on.secondaryContainer : Material3.on.surfaceVariant
                font.family: Material3.fontFamily
                font.pixelSize: Material3.labelSize
                font.weight: root.selected ? Font.Medium : Font.Normal
            }
        }
    }
}
