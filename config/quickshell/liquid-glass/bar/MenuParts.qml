import QtQuick
import "../components"
import "../themes"

// The pieces the menu bar's menus are made of, used as MenuParts.Entry and so
// on. Inline components cannot see a file's ids, so each carries its own
// colors.
QtObject {
    component Separator: Item {
        width: parent ? parent.width : 0
        height: 9

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            height: 1
            color: Material3.glassFill(0.12)
        }
    }

    // Small heading above a group of entries.
    component Section: Item {
        property alias text: sectionText.text
        width: parent ? parent.width : 0
        height: 22

        Text {
            id: sectionText
            anchors.left: parent.left
            anchors.leftMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            color: Material3.glassDim
            font.family: Material3.fontFamily
            font.pixelSize: 11
            font.weight: Font.DemiBold
        }
    }

    // A line of plain text, for empty lists and status.
    component Note: Item {
        property alias text: noteText.text
        width: parent ? parent.width : 0
        height: 28

        Text {
            id: noteText
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            color: Material3.glassDim
            font.family: Material3.fontFamily
            font.pixelSize: 12
            elide: Text.ElideRight
        }
    }

    // A network, device or output: a round icon that takes the accent when it is
    // the one in use, its name, and an optional detail and trailing icon.
    component Entry: Item {
        id: entry
        property string iconName: ""
        property string label: ""
        property string detail: ""
        property string trailingIcon: ""
        property bool lit: false
        signal tapped()

        width: parent ? parent.width : 0
        height: 36

        Rectangle {
            anchors.fill: parent
            radius: Material3.glassRadius(8)
            color: Material3.glassWash
            opacity: entryHover.hovered ? 0.1 : 0
        }
        Rectangle {
            id: entryDot
            anchors.left: parent.left
            anchors.leftMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            width: 26
            height: 26
            radius: 13
            color: entry.lit ? Material3.primary : Material3.glassFill(0.14)

            Icon {
                anchors.centerIn: parent
                name: entry.iconName
                size: 14
                fill: true
                color: entry.lit ? Material3.on.primary : Material3.glassInk
            }
        }
        Column {
            anchors.left: entryDot.right
            anchors.leftMargin: 9
            anchors.right: entryTrail.left
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter

            Text {
                width: parent.width
                text: entry.label
                color: Material3.glassInk
                font.family: Material3.fontFamily
                font.pixelSize: 13
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
            Text {
                width: parent.width
                visible: entry.detail !== ""
                text: entry.detail
                color: Material3.glassDim
                font.family: Material3.fontFamily
                font.pixelSize: 10
                elide: Text.ElideRight
            }
        }
        Icon {
            id: entryTrail
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            width: entry.trailingIcon !== "" ? 14 : 0
            visible: entry.trailingIcon !== ""
            name: entry.trailingIcon !== "" ? entry.trailingIcon : "circle"
            size: 12
            color: Material3.glassDim
        }
        HoverHandler { id: entryHover }
        TapHandler { onTapped: entry.tapped() }
    }

    // A command at the bottom of a menu, like "Wi-Fi Settings…".
    component Command: Item {
        id: action
        property string label: ""
        signal tapped()

        width: parent ? parent.width : 0
        height: 28

        Rectangle {
            anchors.fill: parent
            radius: Material3.glassRadius(8)
            color: Material3.glassWash
            opacity: actionHover.hovered ? 0.1 : 0
        }
        Text {
            anchors.left: parent.left
            anchors.leftMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: action.label
            color: Material3.glassInk
            font.family: Material3.fontFamily
            font.pixelSize: 13
        }
        HoverHandler { id: actionHover }
        TapHandler { onTapped: action.tapped() }
    }
}
