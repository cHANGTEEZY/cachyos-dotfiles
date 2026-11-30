import QtQuick
import Quickshell.Widgets
import "../themes"

// One spotlight result. The selection fill is drawn by the list (a shared
// liquid highlight); a row only tints on hover.
Item {
    id: row

    property string name: ""
    property string detail: ""
    property string iconSource: ""
    property string glyph: ""
    property bool selected: false

    signal activated()

    implicitHeight: 50

    HoverHandler { id: hover }
    TapHandler { onTapped: row.activated() }

    Rectangle {
        anchors.fill: parent
        anchors.leftMargin: 8
        anchors.rightMargin: 8
        radius: 14
        color: Material3.withAlpha(Material3.on.surface, 0.04)
        opacity: hover.hovered && !row.selected ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Material3.durationShort } }
    }

    Item {
        id: iconSlot
        width: 28
        height: 28
        anchors.left: parent.left
        anchors.leftMargin: 20
        anchors.verticalCenter: parent.verticalCenter

        IconImage {
            anchors.fill: parent
            visible: row.iconSource !== ""
            source: row.iconSource
            asynchronous: true
            implicitSize: 28
        }
        Text {
            anchors.centerIn: parent
            visible: row.iconSource === ""
            text: row.glyph !== "" ? row.glyph
                : (row.name.length > 0 ? row.name.charAt(0).toUpperCase() : "?")
            color: Material3.on.surfaceVariant
            font.family: Material3.fontFamilyMono
            font.pixelSize: 17
        }
    }

    Column {
        anchors.left: iconSlot.right
        anchors.leftMargin: 14
        anchors.right: hint.left
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1

        Text {
            width: parent.width
            elide: Text.ElideRight
            text: row.name
            color: Material3.withAlpha(Material3.on.surface, row.selected ? 1 : 0.86)
            font.family: Material3.fontFamily
            font.pixelSize: 15
            font.weight: row.selected ? Font.Medium : Font.Normal
        }
        Text {
            width: parent.width
            elide: Text.ElideRight
            visible: row.detail !== ""
            text: row.detail
            color: Material3.withAlpha(Material3.on.surfaceVariant, 0.8)
            font.family: Material3.fontFamily
            font.pixelSize: 12
        }
    }

    // "open" hint on the selected row only.
    Text {
        id: hint
        anchors.right: parent.right
        anchors.rightMargin: 22
        anchors.verticalCenter: parent.verticalCenter
        text: "↵"
        color: Material3.on.surfaceVariant
        font.family: Material3.fontFamily
        font.pixelSize: 14
        opacity: row.selected ? 0.8 : 0
        Behavior on opacity { NumberAnimation { duration: Material3.durationShort } }
    }
}
