import QtQuick
import "../../themes"

// Small keyboard-key glyph chip — used to render a single key in a
// keybinding sequence (e.g. "Super", "Shift", "Q").
Rectangle {
    id: root

    property string key: ""

    implicitWidth: label.implicitWidth + 18
    implicitHeight: 26
    radius: Material3.shapeSM
    color: Material3.surfaceContainerHighest
    border.width: 1
    border.color: Material3.outlineVariant

    Text {
        id: label
        anchors.centerIn: parent
        text: root.key
        color: Material3.on.surface
        font.family: Material3.fontFamilyMono
        font.pixelSize: Material3.labelSize
        font.weight: Font.Medium
    }
}
