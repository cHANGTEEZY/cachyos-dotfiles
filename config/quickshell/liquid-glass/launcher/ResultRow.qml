import QtQuick
import Quickshell
import Quickshell.Widgets
import "../components"
import "../themes"

// One row of the console launcher: an application, an action, a clipboard
// entry, or the shell-command fallback.
//
// The selected row is the only one with any fill, a lit leading edge, and a
// visible hint (`↵ OPEN`) — everything else stays flat, so a full list reads
// as a list and the selection is unmistakable from across the screen.
Item {
    id: root

    property string name: ""
    property string detail: ""
    property string iconSource: ""
    // Typographic stand-in when there is no app icon (the command row).
    property string glyph: ""
    // Shown on the selected row: what Return does to it.
    property string hint: "↵ RUN"
    property bool selected: false
    // Rows inside the results list leave the selection fill to the list's
    // shared liquid highlight; a standalone row draws its own.
    property bool ownHighlight: true

    signal activated()

    implicitHeight: 52

    Rectangle {
        anchors.fill: parent
        color: root.selected && root.ownHighlight
            ? Material3.withAlpha(Material3.primary, 0.12)
            : hover.hovered ? Material3.withAlpha(Material3.on.surface,
                                                  Material3.stateHover)
            : "transparent"

        Behavior on color { ColorAnimation { duration: Material3.durationShort } }
    }

    Rectangle {
        width: 2
        height: parent.height
        anchors.left: parent.left
        color: Material3.primary
        visible: root.selected && root.ownHighlight
    }

    HoverHandler { id: hover }
    TapHandler { onTapped: root.activated() }

    // ── Icon ─────────────────────────────────────────────────────
    Item {
        id: iconSlot
        width: 24
        height: 24
        anchors.left: parent.left
        anchors.leftMargin: 18
        anchors.verticalCenter: parent.verticalCenter

        IconImage {
            anchors.fill: parent
            visible: root.iconSource !== ""
            source: root.iconSource
            asynchronous: true
            // Without this, SVG icons are rasterised against an unbounded
            // implicit size and Qt logs "requested buffer size is too big"
            // once per icon, per repaint.
            implicitSize: 24
        }

        Text {
            anchors.centerIn: parent
            visible: root.iconSource === ""
            // Falls back to the row's own initial when there is no glyph and
            // no themed icon, which is better than a blank column.
            text: root.glyph !== "" ? root.glyph
                : (root.name.length > 0 ? root.name.charAt(0).toUpperCase() : "?")
            color: root.selected ? Material3.primary : Material3.on.surfaceVariant
            font.family: Material3.fontFamilyMono
            font.pixelSize: Material3.titleSize
        }
    }

    // ── Text ─────────────────────────────────────────────────────
    Column {
        anchors.left: iconSlot.right
        anchors.leftMargin: 14
        anchors.right: runHint.left
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        Text {
            width: parent.width
            elide: Text.ElideRight
            text: root.name
            color: root.selected ? Material3.primary : Material3.on.surface
            font.family: Material3.fontFamily
            font.pixelSize: Material3.bodySize
            font.weight: root.selected ? Font.DemiBold : Font.Normal
        }

        Text {
            width: parent.width
            elide: Text.ElideRight
            visible: root.detail !== ""
            text: root.detail
            color: Material3.on.surfaceVariant
            font.family: Material3.fontFamilyMono
            font.pixelSize: Material3.labelSize
        }
    }

    Text {
        id: runHint
        anchors.right: parent.right
        anchors.rightMargin: 18
        anchors.verticalCenter: parent.verticalCenter
        text: root.hint
        color: Material3.primary
        font.family: Material3.fontFamilyMono
        font.pixelSize: Material3.labelSize
        font.letterSpacing: 1.2
        opacity: root.selected ? 1 : 0

        Behavior on opacity { NumberAnimation { duration: Material3.durationShort } }
    }
}
