import QtQuick
import QtQuick.Shapes
import Qt5Compat.GraphicalEffects
import "../components"
import "../services"
import "../themes"

// Editorial volume popup: a round glass dial that mirrors the physical knob.
// A 270° arc shows the level (0-100%); boost above 100% (the binds allow up
// to 200%) runs a second, accent-coloured arc over the same track.
Item {
    id: knob

    // 0..1 reveal from the window (fade/scale in and out).
    property real reveal: 1
    // The screen, and where this dial's window sits on it (for refraction).
    property var screen: null
    property real windowX: 0
    property real windowY: 0

    readonly property real level: AudioService.volume
    readonly property bool muted: AudioService.muted

    // Arc sweeps, sprung so the ring moves like a dial rather than stepping.
    property real mainSweep: 270 * Math.min(1, level)
    property real boostSweep: 270 * Math.max(0, Math.min(1, level - 1))
    Behavior on mainSweep { SpringAnimation { spring: 5; damping: 0.42; epsilon: 0.2 } }
    Behavior on boostSweep { SpringAnimation { spring: 5; damping: 0.42; epsilon: 0.2 } }

    width: 124
    height: 124
    opacity: reveal
    scale: 0.88 + 0.12 * reveal

    readonly property color ink: Material3.darkMode ? "#ededea" : Material3.on.surface

    // Shadow below only, as under the dock capsule.
    RectangularGlow {
        x: parent.width * 0.12
        y: parent.height * 0.38
        width: parent.width * 0.76
        height: parent.height * 0.62
        cornerRadius: width / 2
        glowRadius: 14
        spread: 0
        color: Qt.rgba(0, 0, 0, Material3.darkMode ? 0.45 : 0.16)
    }

    Rectangle {
        id: disc
        anchors.fill: parent
        radius: width / 2
        color: Material3.darkMode
            ? Material3.withAlpha(Material3.surfaceContainer, 0.62)
            : Qt.rgba(1, 1, 1, 0.7)

        Refraction {
            target: disc
            screen: knob.screen
            source: "screen"
            radius: disc.radius
            windowX: knob.windowX
            windowY: knob.windowY
            follow: knob.scale
            strength: knob.reveal * (Material3.darkMode ? 1 : 0.6)
        }

        ShaderEffect {
            anchors.fill: parent
            fragmentShader: Qt.resolvedUrl("../dock/droplet.frag.qsb")
            property vector2d itemSize: Qt.vector2d(width, height)
            property real radius: disc.radius
            property real angle: edge.angle
            property real strength: Material3.darkMode ? 0.8 : 0.5
        }

        ChromeEdge {
            id: edge
            radius: disc.radius
            restIntensity: 0.4
            bandScale: 0.6
        }
    }

    Shape {
        id: ring
        anchors.fill: parent
        anchors.margins: 12
        preferredRendererType: Shape.CurveRenderer
        readonly property real r: width / 2 - 2

        // Track
        ShapePath {
            fillColor: "transparent"
            strokeColor: Material3.withAlpha(knob.ink, 0.12)
            strokeWidth: 3
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: ring.width / 2; centerY: ring.height / 2
                radiusX: ring.r; radiusY: ring.r
                startAngle: 135; sweepAngle: 270
            }
        }
        // Level
        ShapePath {
            fillColor: "transparent"
            strokeColor: knob.muted ? Material3.withAlpha(knob.ink, 0.3) : knob.ink
            strokeWidth: knob.mainSweep > 0.5 ? 3 : 0
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: ring.width / 2; centerY: ring.height / 2
                radiusX: ring.r; radiusY: ring.r
                startAngle: 135; sweepAngle: knob.mainSweep
            }
        }
        // Boost above 100%
        ShapePath {
            fillColor: "transparent"
            strokeColor: knob.muted ? "transparent" : Material3.primary
            strokeWidth: knob.boostSweep > 0.5 ? 3 : 0
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: ring.width / 2; centerY: ring.height / 2
                radiusX: ring.r; radiusY: ring.r
                startAngle: 135; sweepAngle: knob.boostSweep
            }
        }
    }

    Column {
        anchors.centerIn: parent
        spacing: 2
        Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            name: AudioService.volumeIcon
            size: 17
            color: Material3.withAlpha(knob.ink, knob.muted ? 0.5 : 0.8)
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: knob.muted ? "Muted" : Math.round(knob.level * 100)
            color: Material3.withAlpha(knob.ink, knob.muted ? 0.6 : 1)
            font.family: Material3.fontFamilyMono
            font.pixelSize: knob.muted ? 14 : 24
            font.weight: Font.Light
        }
    }
}
