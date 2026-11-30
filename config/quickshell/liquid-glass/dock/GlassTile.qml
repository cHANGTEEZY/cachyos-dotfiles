import QtQuick
import "../components"
import "../themes"

// One tile of the dock's panel. Active tiles are not tinted blue: they are
// simply brighter glass with a small lit dot, so the chrome edge's light is
// what gives them presence. Put the tile's own content inside.
Rectangle {
    id: root

    property bool active: false
    property bool interactive: true
    signal tapped()

    radius: 18
    color: Material3.withAlpha(Material3.on.surface, active ? 0.085 : 0.035)
    Behavior on color { ColorAnimation { duration: Material3.durationMedium; easing.type: Easing.OutCubic } }

    // The "on" dot, top-right.
    Rectangle {
        visible: root.interactive
        width: 6; height: 6; radius: 3
        anchors.top: parent.top; anchors.right: parent.right
        anchors.margins: 14
        color: root.active ? Material3.on.surface : Material3.withAlpha(Material3.on.surface, 0.18)
        Behavior on color { ColorAnimation { duration: Material3.durationMedium } }
    }

    StateLayer {
        visible: root.interactive
        radius: root.radius
        color: Material3.on.surface
        onTapped: root.tapped()
    }

    // A thin rim that stays on, so the tile's outline reads at rest; hover
    // brightens it.
    ChromeEdge { radius: root.radius; restIntensity: 0.32 }
}
