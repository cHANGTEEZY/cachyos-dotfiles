import QtQuick
import Qt5Compat.GraphicalEffects
import "../themes"

// Turns a rounded, translucent rectangle into liquid glass. Put it inside
// the shape, before the shape's content:
//
//     Rectangle {
//         radius: 20
//         color: Material3.glassTint       // translucent, so the blur shows
//         Glass { screen: card.screen }
//         …content…
//     }
//
// It adds the three things the dock capsule has:
//   - a soft shadow under the shape, so it floats above the screen
//   - refraction at the rim: what is around the shape bends into its edge
//     (a live capture of the screen, running only while the shape is shown)
//   - the droplet light: a highlight on the lit side of the rim, a caustic
//     on the far side, a slight darkening toward the edge
//
// Everything is a child of the shape, so it fades and scales with it; a
// shape at zero opacity also stops the capture.
//
// Blurring what is behind is Hyprland's job; the window's namespace has to
// be in the "quickshell-glass" layer rule (hypr/rules.lua).
Item {
    id: glass
    anchors.fill: parent

    // The shape. Its `radius` is used unless one is given.
    property Item target: parent
    // The screen the shape is on; refraction captures it.
    property var screen: null
    property real radius: target && target.radius !== undefined ? target.radius : 0

    // How strongly the rim bends what is around it, 0..1. At 0 the screen
    // capture stops, so a shape that stays in the scene while hidden should
    // bind this to whatever shows it.
    property real strength: 1
    // How bright the droplet light is.
    property real light: 0.6
    // Where the light comes from, as in ChromeEdge: radians, 0 = up,
    // clockwise. The default is top-left.
    property real angle: -Math.PI / 4

    // Off for shapes that clip their children (the shadow is one), or that
    // draw their own.
    property bool shadow: true

    // Where the shape's window sits on the screen; zero for a window that
    // covers it.
    property real windowX: 0
    property real windowY: 0
    // Bind to whatever moves or scales the shape without changing its own
    // x/y, so the refraction follows it.
    property var follow: null

    // Drawn under the shape's own fill (a child with negative z). The core
    // sits well inside the lower half and the blur is wide: what shows below
    // the shape is a fade with no visible edge.
    RectangularGlow {
        parent: glass.target
        z: -1
        visible: glass.shadow
        readonly property real blur: Math.max(12, Math.min(40, glass.height * 0.2))
        x: glass.width * 0.14
        width: glass.width * 0.72
        y: glass.height * 0.55
        height: Math.max(1, glass.height * 0.45 - blur * 0.7)
        glowRadius: blur
        cornerRadius: blur
        spread: 0
        color: Qt.rgba(0, 0, 0, Material3.darkMode ? 0.32 : 0.14)
    }

    Refraction {
        target: glass.target
        screen: glass.screen
        source: "screen"
        radius: glass.radius
        windowX: glass.windowX
        windowY: glass.windowY
        follow: glass.follow
        strength: glass.strength * (Material3.darkMode ? 1 : 0.6)
    }

    ShaderEffect {
        anchors.fill: parent
        fragmentShader: Qt.resolvedUrl("../dock/droplet.frag.qsb")
        property vector2d itemSize: Qt.vector2d(width, height)
        property real radius: glass.radius
        property real angle: glass.angle
        property real strength: glass.light * (Material3.darkMode ? 1.0 : 0.6)
    }
}
