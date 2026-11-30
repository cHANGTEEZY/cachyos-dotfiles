import QtQuick
import "../../components"
import "../../themes"

// Square titlebar button. Used for the window controls (minimise / maximise /
// close), which draw a typographic `glyph` rather than a Material Symbol so
// the three read as one set at this size — the icon font's window glyphs
// differ in weight and optical size enough to look mismatched in a row.
//
// Set `iconName` instead for buttons that do want a Material Symbol (the
// theme toggle). Sharing the component rather than dropping a round
// IconButton beside it keeps everything in the titlebar's right-hand cluster
// the same size and shape.
Item {
    id: root

    property string glyph: ""
    property string iconName: ""
    property color accent: Material3.on.surfaceVariant

    signal tapped()

    implicitWidth: 26
    implicitHeight: 26

    Rectangle {
        anchors.fill: parent
        radius: Material3.shapeSM
        color: hover.hovered ? Material3.withAlpha(root.accent, 0.15) : "transparent"
        border.width: 1
        border.color: hover.hovered ? root.accent : Material3.outlineVariant

        Behavior on color { ColorAnimation { duration: Material3.durationShort } }
        Behavior on border.color { ColorAnimation { duration: Material3.durationShort } }
    }

    Icon {
        anchors.centerIn: parent
        visible: root.iconName !== ""
        name: root.iconName
        size: 15
        color: hover.hovered ? root.accent : Material3.on.surfaceVariant

        Behavior on color { ColorAnimation { duration: Material3.durationShort } }
    }

    Text {
        anchors.centerIn: parent
        visible: root.iconName === ""
        text: root.glyph
        color: hover.hovered ? root.accent : Material3.on.surfaceVariant
        font.family: Material3.fontFamilyMono
        font.pixelSize: Material3.bodySize

        Behavior on color { ColorAnimation { duration: Material3.durationShort } }
    }

    HoverHandler { id: hover }
    TapHandler { onTapped: root.tapped() }
}
