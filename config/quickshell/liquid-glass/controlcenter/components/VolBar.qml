import QtQuick
import "../../components"
import "../../themes"

// Compact labeled volume row — icon + name + MSlider + percentage,
// used for per-app volume rows in the Sound section (≈ JSX `VolBar`).
Item {
    id: root

    property string label: ""
    property string iconName: "volume_up"
    property real value: 0.7

    signal moved(real value)

    implicitHeight: 40
    width: parent ? parent.width : 0

    Row {
        anchors.fill: parent
        spacing: 12

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: root.iconName
            size: 18
            color: Material3.on.surfaceVariant
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: 96
            text: root.label
            color: Material3.on.surface
            font.family: Material3.fontFamily
            font.pixelSize: Material3.bodySize
            elide: Text.ElideRight
        }

        MSlider {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 96 - 18 - parent.spacing * 2
            value: root.value
            onMoved: (v) => { root.value = v; root.moved(v) }
        }
    }
}
