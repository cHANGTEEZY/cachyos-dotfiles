import QtQuick
import "../../components"
import "../../themes"

// M3 button — `variant`: "filled" | "tonal" | "text" | "outlined".
Item {
    id: root

    property string text: ""
    property string iconName: ""
    property string variant: "filled"
    signal clicked()

    readonly property color _bg: variant === "filled" ? Material3.primary
                               : variant === "tonal"  ? Material3.secondaryContainer
                               : "transparent"
    readonly property color _fg: variant === "filled" ? Material3.on.primary
                               : variant === "tonal"  ? Material3.on.secondaryContainer
                               : Material3.primary

    implicitWidth: row.implicitWidth + 32
    implicitHeight: 40

    // Item.enabled already blocks the StateLayer's tap handler; this just
    // makes the disabled state visible rather than silently inert.
    opacity: root.enabled ? 1 : Material3.stateDisable
    Behavior on opacity { NumberAnimation { duration: Material3.durationShort } }

    Surface {
        anchors.fill: parent
        radius: Material3.shapeSM
        restColor: root._bg
        borderColorRest: root.variant === "outlined" ? Material3.outline : "transparent"

        StateLayer {
            anchors.fill: parent
            radius: Material3.shapeSM
            color: root._fg
            onTapped: root.clicked()
        }

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 8

            Icon {
                visible: root.iconName !== ""
                anchors.verticalCenter: parent.verticalCenter
                name: root.iconName
                size: 18
                color: root._fg
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.text
                color: root._fg
                font.family: Material3.fontFamily
                font.pixelSize: Material3.bodySize
                font.weight: Font.Medium
            }
        }
    }
}
