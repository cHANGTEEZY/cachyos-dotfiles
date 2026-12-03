import QtQuick
import Quickshell.Widgets
import "../components"
import "../themes"

// One spotlight row: an application, an action, the calculator's answer, a
// shell command, or a clipboard entry. Clicking it activates it. The
// selection fill is drawn by the list (a shared liquid highlight), so a row
// only tints on hover.
//
// What leads the row is the first of these that is set: a thumbnail, a
// colour swatch, a themed icon, an icon-font glyph, a plain character.
// An app row also has a pin that keeps the app in the dock.
Item {
    id: row

    property string name: ""
    property string detail: ""
    // Themed icon path.
    property string iconSource: ""
    // Icon-font glyph name (components/Icon).
    property string iconName: ""
    property string glyph: ""
    // Path of an image preview.
    property string thumb: ""
    // A colour to show as a swatch.
    property string swatch: ""
    // Let the name run to two lines.
    property bool wrap: false
    // Show a bin that asks for the row to be removed.
    property bool removable: false
    // Show a pin that keeps the app in the dock, lit while it is there.
    property bool pinnable: false
    property bool pinned: false
    property bool selected: false
    // Set for a moment after this row was copied.
    property bool copied: false

    signal activated()
    signal removeRequested()
    signal pinRequested()

    readonly property bool hasThumb: thumb !== ""
    // Glyphs and swatches sit in a small tile; app icons stand on their own.
    readonly property bool tiled: !hasThumb && iconSource === ""

    implicitHeight: 50

    HoverHandler { id: hover }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: row.activated()
    }

    Rectangle {
        anchors.fill: parent
        anchors.leftMargin: 8
        anchors.rightMargin: 8
        radius: 14
        color: Material3.withAlpha(Material3.on.surface, 0.04)
        opacity: hover.hovered && !row.selected ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Material3.durationShort } }
    }

    // ── Leading ──────────────────────────────────────────────────
    Item {
        id: lead
        width: row.hasThumb ? 96 : 30
        height: row.hasThumb ? 60 : 30
        anchors.left: parent.left
        anchors.leftMargin: 20
        anchors.verticalCenter: parent.verticalCenter

        ClippingRectangle {
            anchors.fill: parent
            visible: row.hasThumb || row.tiled
            radius: row.hasThumb ? 10 : 9
            color: row.swatch !== "" ? row.swatch
                : Material3.withAlpha(Material3.on.surface, 0.06)
            border.width: 1
            border.color: Material3.withAlpha(Material3.on.surface, 0.09)

            Image {
                anchors.fill: parent
                visible: row.hasThumb
                source: row.hasThumb ? "file://" + row.thumb : ""
                sourceSize: Qt.size(192, 120)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
            }
        }

        IconImage {
            anchors.centerIn: parent
            width: 28
            height: 28
            visible: !row.hasThumb && row.iconSource !== ""
            source: row.iconSource
            asynchronous: true
            // Without this, SVG icons are rasterised against an unbounded
            // implicit size and Qt logs "requested buffer size is too big".
            implicitSize: 28
        }
        Icon {
            anchors.centerIn: parent
            visible: row.tiled && row.swatch === "" && row.iconName !== ""
            name: row.iconName !== "" ? row.iconName : "circle"
            size: 15
            color: Material3.on.surfaceVariant
        }
        Text {
            anchors.centerIn: parent
            visible: row.tiled && row.swatch === "" && row.iconName === ""
            // Falls back to the row's own initial, which is better than a
            // blank tile.
            text: row.glyph !== "" ? row.glyph
                : (row.name.length > 0 ? row.name.charAt(0).toUpperCase() : "?")
            color: Material3.on.surfaceVariant
            font.family: Material3.fontFamilyMono
            font.pixelSize: 15
        }
    }

    // ── Text ─────────────────────────────────────────────────────
    Column {
        anchors.left: lead.right
        anchors.leftMargin: 14
        anchors.right: row.pinnable ? pin.left : trailing.left
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        spacing: row.wrap ? 2 : 1

        Text {
            width: parent.width
            text: row.name
            textFormat: Text.PlainText
            color: Material3.withAlpha(Material3.on.surface, row.selected ? 1 : 0.86)
            font.family: Material3.fontFamily
            font.pixelSize: row.wrap ? 14 : 15
            font.weight: row.selected ? Font.Medium : Font.Normal
            // Copied text gets two lines so more of it can be told apart;
            // it breaks anywhere, since links and paths have no spaces.
            wrapMode: row.wrap ? Text.WrapAnywhere : Text.NoWrap
            maximumLineCount: row.wrap ? 2 : 1
            elide: Text.ElideRight
            lineHeight: row.wrap ? 1.08 : 1
        }
        Text {
            width: parent.width
            visible: row.detail !== ""
            text: row.detail
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Material3.withAlpha(Material3.on.surfaceVariant, 0.8)
            font.family: Material3.fontFamily
            font.pixelSize: 12
        }
    }

    // ── Pin, before the Return hint on an app row ───────────────
    Rectangle {
        id: pin
        width: 28
        height: 28
        radius: 14
        anchors.right: trailing.left
        anchors.rightMargin: 6
        anchors.verticalCenter: parent.verticalCenter
        visible: row.pinnable
        // A kept app shows its pin all the time; the others only on hover
        // or when selected.
        opacity: hover.hovered || row.selected ? 1 : row.pinned ? 0.6 : 0
        Behavior on opacity { NumberAnimation { duration: Material3.durationShort } }

        color: pinArea.containsMouse
            ? Material3.withAlpha(Material3.on.surface, pinArea.pressed ? 0.16 : 0.11)
            : Material3.withAlpha(Material3.on.surface, row.pinned ? 0.08 : 0.05)
        Behavior on color { ColorAnimation { duration: Material3.durationShort } }

        Icon {
            anchors.centerIn: parent
            name: "push_pin"
            size: 14
            color: row.pinned ? Material3.primary : Material3.on.surfaceVariant
        }

        MouseArea {
            id: pinArea
            anchors.fill: parent
            anchors.margins: -3
            hoverEnabled: true
            enabled: pin.opacity > 0.5
            cursorShape: Qt.PointingHandCursor
            onClicked: row.pinRequested()
        }
    }

    // ── Trailing: "Copied", the bin, or the Return hint ──────────
    Item {
        id: trailing
        width: row.copied ? copiedRow.implicitWidth : 28
        height: 28
        anchors.right: parent.right
        anchors.rightMargin: 20
        anchors.verticalCenter: parent.verticalCenter

        Row {
            id: copiedRow
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            spacing: 5
            visible: row.copied

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: "check"
                size: 14
                color: Material3.success
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Copied"
                color: Material3.success
                font.family: Material3.fontFamily
                font.pixelSize: 12
                font.weight: Font.Medium
            }
        }

        Text {
            anchors.centerIn: parent
            visible: !row.copied && !row.removable
            text: "↵"
            color: Material3.on.surfaceVariant
            font.family: Material3.fontFamily
            font.pixelSize: 14
            opacity: row.selected ? 0.8 : 0
            Behavior on opacity { NumberAnimation { duration: Material3.durationShort } }
        }

        Rectangle {
            id: bin
            anchors.fill: parent
            radius: 14
            visible: !row.copied && row.removable
            opacity: hover.hovered || row.selected ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Material3.durationShort } }

            color: binArea.containsMouse
                ? Material3.withAlpha(Material3.error, binArea.pressed ? 0.3 : 0.2)
                : Material3.withAlpha(Material3.on.surface, 0.06)
            Behavior on color { ColorAnimation { duration: Material3.durationShort } }

            Icon {
                anchors.centerIn: parent
                name: "delete"
                size: 14
                color: binArea.containsMouse ? Material3.error : Material3.on.surfaceVariant
            }

            MouseArea {
                id: binArea
                anchors.fill: parent
                // A little wider than the circle, so it is easy to hit.
                anchors.margins: -4
                hoverEnabled: true
                enabled: bin.opacity > 0.5
                cursorShape: Qt.PointingHandCursor
                onClicked: row.removeRequested()
            }
        }
    }
}
