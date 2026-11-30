import QtQuick
import "../../themes"

// A single settings row: label + optional description on the left,
// an arbitrary trailing control on the right (≈ JSX `Row`). Trailing
// controls are declared as plain children — e.g.:
//   SettingsRow { label: "Wi-Fi"; MSwitch { checked: true } }
Item {
    id: root

    default property alias controlData: controlSlot.data
    property string label: ""
    property string description: ""

    implicitHeight: Math.max(textCol.implicitHeight, controlSlot.implicitHeight) + 4
    width: parent ? parent.width : 0

    Row {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 16

        Column {
            id: textCol
            width: parent.width - controlSlot.implicitWidth - (controlSlot.implicitWidth > 0 ? parent.spacing : 0)
            spacing: 2
            anchors.verticalCenter: parent.verticalCenter

            Text {
                width: parent.width
                text: root.label
                color: Material3.on.surface
                font.family: Material3.fontFamily
                font.pixelSize: Material3.bodySize
                font.weight: Font.Medium
                elide: Text.ElideRight
            }
            Text {
                width: parent.width
                visible: root.description !== ""
                text: root.description
                color: Material3.on.surfaceVariant
                font.family: Material3.fontFamily
                font.pixelSize: Material3.labelSize
                wrapMode: Text.WordWrap
            }
        }

        Item {
            id: controlSlot
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: childrenRect.width
            implicitHeight: childrenRect.height
            width: implicitWidth
            height: implicitHeight
        }
    }
}
