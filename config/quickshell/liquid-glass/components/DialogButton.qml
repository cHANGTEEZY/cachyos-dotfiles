import QtQuick
import "../themes"

// Squared-off button for ConfirmDialog. Lives here rather than reusing the
// control centre's MButton so `components/` stays free of a dependency on
// `controlcenter/`, and so the destructive variant can be outlined-in-error
// instead of filled — a filled red button is the loudest thing on the panel
// and invites the reflex click this whole dialog exists to prevent.
Item {
    id: root

    property string text: ""
    property bool danger: false
    property color accent: Material3.error

    signal clicked()

    readonly property color _fg: root.danger ? root.accent : Material3.on.surfaceVariant
    readonly property color _border: root.danger ? root.accent : Material3.outline

    // Editorial themes: glass pills in sentence case; the destructive one is
    // marked by its colour and a faint tint, not a box.
    readonly property bool editorial: Material3.chromeEdges
    implicitWidth: label.implicitWidth + (editorial ? 40 : 34)
    implicitHeight: editorial ? 40 : 34

    Rectangle {
        anchors.fill: parent
        radius: root.editorial ? height / 2 : Material3.shapeSM
        color: root.editorial
               ? (root.danger ? Material3.withAlpha(root.accent, 0.14) : Material3.withAlpha(Material3.on.surface, 0.07))
               : root.danger ? Material3.withAlpha(root.accent, 0.10) : "transparent"
        border.width: 1
        border.color: root.editorial
               ? (root.danger ? Material3.withAlpha(root.accent, 0.35) : Material3.withAlpha(Material3.on.surface, 0.1))
               : root._border

        StateLayer {
            anchors.fill: parent
            radius: parent.radius
            color: root._fg
            onTapped: root.clicked()
        }

        Text {
            id: label
            anchors.centerIn: parent
            text: root.editorial ? root.text : root.text.toUpperCase()
            color: root.editorial && !root.danger ? Material3.on.surface : root._fg
            font.family: root.editorial ? Material3.fontFamily : Material3.fontFamilyMono
            font.pixelSize: root.editorial ? Material3.bodySize + 1 : Material3.labelSize
            font.weight: Font.Medium
            font.letterSpacing: root.editorial ? 0 : 1.2
        }
    }
}
