import QtQuick
import "../themes"

// M3 icon button / toggle tile: tonal Surface + glyph + state layer.
// `checked` swaps the container to `primaryContainer` (M3 selected-toggle
// look) and fills the glyph; `accent` lets callers tint unchecked icons
// (e.g. red for power actions) without losing the tonal container.
Item {
    id: root

    property string iconName: "circle"
    property bool checked: false
    property bool round: true
    property color accent: Material3.on.surface
    property real diameter: 40
    // Passed to the Surface: a thin always-on chrome outline (0 = off).
    property real edgeRest: 0

    signal clicked()

    implicitWidth: diameter
    implicitHeight: diameter

    Surface {
        id: surface
        anchors.fill: parent
        tonal: root.checked
        radius: root.round ? Material3.shapeFull : Material3.shapeMD
        restColor: Material3.surfaceContainerHighest
        tonalColor: Material3.primaryContainer

        StateLayer {
            color: root.checked ? Material3.on.primaryContainer : root.accent
            radius: surface.radius
            onTapped: root.clicked()
        }

        Icon {
            anchors.centerIn: parent
            name: root.iconName
            fill: root.checked
            size: root.diameter * 0.5
            color: root.checked ? Material3.on.primaryContainer : root.accent

            Behavior on color { ColorAnimation { duration: Material3.durationShort } }
        }
    }
}
