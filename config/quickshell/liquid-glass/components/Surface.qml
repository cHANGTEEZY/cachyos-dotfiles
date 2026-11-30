import QtQuick
import "../themes"

// M3 tonal surface container — the base of pills, cards, chips and tiles.
// Springs its radius/color when `tonal` toggles, giving the "shape morph"
// feel M3 uses for selected states.
Rectangle {
    id: root

    property bool tonal: false
    property color restColor: Material3.surfaceContainer
    property color tonalColor: Material3.primaryContainer
    property color borderColorRest: "transparent"
    // Resting brightness of the chrome edge (0 = only on hover). Controls
    // that should show their outline at rest, like the dock panel's, set it.
    property real edgeRest: 0

    radius: Material3.shapeLG
    color: tonal ? tonalColor : restColor
    border.width: borderColorRest === "transparent" ? 0 : 1
    border.color: borderColorRest

    Behavior on color {
        ColorAnimation { duration: Material3.durationMedium; easing.type: Easing.OutCubic }
    }

    // Declared here, so it sits beneath whatever content the user of a
    // Surface puts inside it; it only draws a thin band at the edge.
    ChromeEdge {
        restIntensity: root.edgeRest
        radii: Qt.vector4d(root.topLeftRadius, root.topRightRadius,
                           root.bottomRightRadius, root.bottomLeftRadius)
    }
    Behavior on radius {
        SpringAnimation {
            mass: Material3.springMass
            spring: Material3.springStiffness
            damping: Material3.springDamping
        }
    }
}
