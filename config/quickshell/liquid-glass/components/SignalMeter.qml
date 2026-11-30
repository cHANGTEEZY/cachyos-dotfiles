import QtQuick
import "../themes"

// Four-segment signal strength meter, drawn with plain rectangles rather than
// a font glyph — Material Symbols' wifi-bar icons are a separate codepoint per
// level, and stepping bars are both easier to read at this size and closer to
// the segmented HUD language the rest of the shell uses.
Item {
    id: root

    // How many segments are lit, 0..4.
    property int bars: 0
    property color activeColor: Material3.info
    property color inactiveColor: Material3.outlineVariant

    implicitWidth: row.implicitWidth
    implicitHeight: 14

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        // Explicit height (that of the tallest segment) so the segments can
        // bottom-anchor to it without the Row's implicit height depending on
        // children that in turn depend on the Row — a binding loop.
        height: 13

        Repeater {
            model: 4

            Rectangle {
                required property int index

                width: 3
                // Each segment is taller than the last, so level reads from
                // the silhouette even before color is taken in.
                height: 4 + index * 3
                anchors.bottom: parent.bottom
                radius: 0
                color: index < root.bars ? root.activeColor : root.inactiveColor

                Behavior on color {
                    ColorAnimation { duration: Material3.durationShort }
                }
            }
        }
    }
}
