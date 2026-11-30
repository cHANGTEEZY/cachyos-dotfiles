import QtQuick
import Qt5Compat.GraphicalEffects
import "../themes"

// A strip of items that sits still when it fits and, when it doesn't,
// scrolls sideways in a seamless loop (the content is drawn twice, so the
// second copy slides in as the first slides out). Put the items in `content`.
Item {
    id: root

    default property alias content: first.data
    property int gap: 28
    // Pixels per second.
    property real speed: 38
    property bool running: true

    readonly property bool overflowing: first.implicitWidth > width
    implicitHeight: first.implicitHeight
    clip: true

    Item {
        id: track
        height: parent.height
        x: root.overflowing ? 0 : (root.width - first.implicitWidth) / 2

        Row {
            id: first
            anchors.verticalCenter: parent.verticalCenter
            spacing: root.gap
        }
        // Second copy for the seamless loop, only while scrolling.
        ShaderEffectSource {
            visible: root.overflowing
            x: first.implicitWidth + root.gap
            anchors.verticalCenter: parent.verticalCenter
            width: first.implicitWidth
            height: first.implicitHeight
            sourceItem: first
            live: true
        }

        NumberAnimation on x {
            running: root.overflowing && root.running && !Material3.reduceMotion
            from: 0
            to: -(first.implicitWidth + root.gap)
            duration: (first.implicitWidth + root.gap) / root.speed * 1000
            loops: Animation.Infinite
        }
    }

    // Soft fade at both ends so items slide in and out instead of being cut.
    // A real alpha mask, not painted-over boxes, so it works on any glass.
    layer.enabled: overflowing
    layer.effect: OpacityMask {
        maskSource: Rectangle {
            width: root.width
            height: root.height
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: Math.min(0.5, 20 / Math.max(1, root.width)); color: "black" }
                GradientStop { position: Math.max(0.5, 1 - 20 / Math.max(1, root.width)); color: "black" }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
    }
}
