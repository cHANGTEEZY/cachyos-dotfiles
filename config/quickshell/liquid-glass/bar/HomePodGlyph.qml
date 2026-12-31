import QtQuick
import Qt5Compat.GraphicalEffects
import "../themes"

// A small HomePod mini, seen slightly from above. The light on top is off
// while it cannot be reached, still while it waits, and moves while it plays.
Item {
    id: glyph

    property bool on: false
    property bool playing: false

    width: 58
    height: 54

    // Light from the top spills onto the glass around it.
    RectangularGlow {
        x: 14
        y: 6
        width: 30
        height: 6
        glowRadius: 14
        cornerRadius: 14
        spread: 0
        color: Material3.withAlpha(Material3.primary, 0.55)
        opacity: glyph.playing ? 1 : glyph.on ? 0.35 : 0
        Behavior on opacity { NumberAnimation { duration: Material3.durationLong } }
    }

    // The fabric body.
    Rectangle {
        anchors.fill: parent
        anchors.topMargin: 2
        radius: 25
        gradient: Gradient {
            GradientStop { position: 0; color: Material3.darkMode ? "#6a6a70" : "#f4f4f6" }
            GradientStop { position: 0.55; color: Material3.darkMode ? "#3c3c41" : "#d4d4d9" }
            GradientStop { position: 1; color: Material3.darkMode ? "#1e1e22" : "#a4a4ab" }
        }
        border.width: 1
        border.color: Material3.glassFill(0.16)
    }

    // The touch surface: a disc, flattened by the angle.
    Rectangle {
        id: top
        anchors.horizontalCenter: parent.horizontalCenter
        y: 4
        width: 38
        height: 38
        radius: 19
        color: "#0c0c0f"
        transform: Scale { yScale: 0.36 }

        ConicalGradient {
            id: light
            anchors.fill: parent
            anchors.margins: 3
            source: Rectangle { width: light.width; height: light.height; radius: width / 2 }
            opacity: glyph.playing ? 1 : glyph.on ? 0.45 : 0
            Behavior on opacity { NumberAnimation { duration: Material3.durationLong } }
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#ff6ea9" }
                GradientStop { position: 0.25; color: "#ffb45e" }
                GradientStop { position: 0.5; color: "#5ee7d6" }
                GradientStop { position: 0.75; color: "#7a8cff" }
                GradientStop { position: 1.0; color: "#ff6ea9" }
            }
            NumberAnimation on angle {
                from: 0
                to: 360
                duration: 7000
                loops: Animation.Infinite
                running: glyph.playing && glyph.visible && !Material3.reduceMotion
            }
        }
        // White at the middle, as the real one is.
        RadialGradient {
            anchors.fill: parent
            anchors.margins: 3
            opacity: light.opacity
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.85) }
                GradientStop { position: 0.5; color: "transparent" }
            }
        }
    }
}
