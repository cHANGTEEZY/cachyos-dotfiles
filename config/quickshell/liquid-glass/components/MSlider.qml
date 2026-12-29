import QtQuick
import "../themes"

// Slider drawn as a thin segmented meter rather than M3's tall pill track:
// a low bar with quarter notches, a hard fill, and a narrow vertical handle.
// `value` is the authoritative binding; drags update it live and emit `moved`
// continuously plus `committed` on release (for backend calls that shouldn't
// be spammed on every pixel of motion).
//
// The icon and readout now sit *beside* the track instead of floating on top
// of it — at this track height there is no room inside, and overlaying them
// on the fill made both hard to read at mid values.
Item {
    id: root

    property real value: 0.5
    // Upper bound for `value` — most sliders are 0..1, but PipeWire volume
    // can be boosted past 100%, so callers raise this to keep the fill from
    // overflowing the track at high values.
    property real maxValue: 1.0
    property color trackColor: Material3.surfaceContainerHighest
    property color fillColor: Material3.primary
    property string iconName: ""
    // Hide the built-in "value*100" readout — set when a wrapping component
    // (e.g. LabeledSlider) renders its own formatted value, or when `value`
    // isn't a percentage and the built-in readout would mislead.
    property bool showReadout: true

    implicitHeight: 30

    // Exposed so callers can avoid fighting an active drag with external
    // live-value bindings (e.g. volume changing via media keys mid-drag).
    readonly property bool dragging: drag.active
    readonly property bool _pressed: drag.active || tap.pressed
    // Follows the animated fill, so a readout beside the track stays in step
    // with the bar instead of jumping ahead of the spring.
    readonly property real shownValue: track.width > 0
        ? Math.max(0, Math.min(root.maxValue, (fill.width / track.width) * root.maxValue))
        : root.value

    signal moved(real value)
    signal committed(real value)

    // 0 at rest, up to ~0.45 while the value moves fast; eases back to 0.
    property real _stretch: 0
    Behavior on _stretch { NumberAnimation { duration: Material3.durationMedium; easing.type: Easing.OutCubic } }
    Timer { id: relax; interval: 60; onTriggered: root._stretch = 0 }

    readonly property real _frac: root.maxValue > 0
        ? Math.max(0, Math.min(1, root.value / root.maxValue)) : 0

    Icon {
        id: leadIcon
        visible: root.iconName !== ""
        width: visible ? 20 : 0
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        name: root.iconName
        size: 18
        color: root.value > 0.02 * root.maxValue
            ? root.fillColor : Material3.on.surfaceVariant

        Behavior on color { ColorAnimation { duration: Material3.durationShort } }
    }

    Text {
        id: readout
        visible: root.showReadout
        width: visible ? 38 : 0
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        horizontalAlignment: Text.AlignRight
        text: Math.round(root.shownValue * 100)
        color: Material3.on.surfaceVariant
        font.family: Material3.fontFamilyMono
        font.pixelSize: Material3.labelSize
    }

    Item {
        id: track

        anchors.left: leadIcon.visible ? leadIcon.right : parent.left
        anchors.leftMargin: leadIcon.visible ? 12 : 0
        anchors.right: readout.visible ? readout.left : parent.right
        anchors.rightMargin: readout.visible ? 12 : 0
        anchors.verticalCenter: parent.verticalCenter
        height: root._pressed ? 10 : 8
        // The bead is taller than the track; let it overflow cleanly.

        Behavior on height {
            NumberAnimation { duration: Material3.durationShort }
        }

        // Chrome themes draw the editorial slider: a 1px hairline track,
        // a thin rounded fill and a glass bead. Others keep the meter.
        readonly property bool editorial: Material3.chromeEdges

        Rectangle {
            visible: !track.editorial
            anchors.fill: parent
            color: root.trackColor
            radius: 0
            border.width: 1
            border.color: Material3.outlineVariant
        }
        Rectangle {
            visible: track.editorial
            width: parent.width
            height: 1
            anchors.verticalCenter: parent.verticalCenter
            color: Material3.outlineVariant
        }

        // Quarter notches, so the track reads as a graduated instrument
        // rather than a plain progress bar.
        Repeater {
            model: track.editorial ? 0 : 3

            Rectangle {
                required property int index
                x: track.width * (index + 1) / 4
                width: 1
                height: parent.height
                color: Material3.withAlpha(Material3.on.surface, 0.25)
            }
        }

        Rectangle {
            id: fill
            width: track.width * root._frac
            height: track.editorial ? 3 : parent.height
            anchors.verticalCenter: parent.verticalCenter
            color: root.fillColor
            radius: track.editorial ? 1.5 : 0

            Behavior on color { ColorAnimation { duration: Material3.durationShort } }
            // A tap glides to the new value; a drag follows the finger 1:1.
            Behavior on width {
                enabled: !drag.active && !Material3.reduceMotion
                SpringAnimation { spring: 4; damping: 0.42; epsilon: 0.25 }
            }

            // How fast the fill edge is moving, for the bead's stretch.
            property real _lastW: 0
            property real _lastT: 0
            onWidthChanged: {
                const now = Date.now(), dt = now - _lastT
                if (dt > 0 && dt < 100)
                    root._stretch = Math.min(0.45, Math.abs(width - _lastW) / dt / 2.2)
                _lastW = width
                _lastT = now
                if (root._stretch > 0) relax.restart()
            }
        }

        // Chrome themes: the handle is a glass bead. It stretches along its
        // motion and thins, like a drop, and its light swings the way it is
        // heading, then everything settles once it stops.
        Rectangle {
            id: bead
            visible: track.editorial
            width: root._pressed ? 20 : 18
            height: width
            radius: width / 2
            x: fill.width - width / 2
            anchors.verticalCenter: parent.verticalCenter
            // Lit from the top-left, like the chrome edge's light.
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.lighter(Material3.surfaceContainerHighest, 1.9) }
                GradientStop { position: 1.0; color: Material3.surfaceContainerLow }
            }
            border.width: 1
            border.color: Material3.withAlpha(Material3.on.surface, 0.16)
            Behavior on width { NumberAnimation { duration: Material3.durationShort; easing.type: Easing.OutCubic } }
            transform: Scale {
                origin.x: bead.width / 2
                origin.y: bead.height / 2
                xScale: 1 + root._stretch
                yScale: 1 - root._stretch * 0.45
            }
            ChromeEdge { radius: bead.radius; restIntensity: 0.8 }
        }

        // Handle: a narrow upright bar straddling the fill's leading edge.
        Rectangle {
            visible: !Material3.chromeEdges
            x: fill.width - width / 2
            anchors.verticalCenter: parent.verticalCenter
            width: root._pressed ? 3 : 2
            height: root._pressed ? 22 : 18
            color: root.fillColor
            radius: 0

            Behavior on width { NumberAnimation { duration: Material3.durationShort } }
            Behavior on height { NumberAnimation { duration: Material3.durationShort } }
        }

        DragHandler {
            id: drag
            target: null
            onActiveChanged: {
                if (!active) root.committed(root.value)
            }
            onCentroidChanged: {
                if (active) {
                    const v = root._posToValue(centroid.position.x)
                    root.value = v
                    root.moved(v)
                }
            }
        }

        TapHandler {
            id: tap
            onTapped: (eventPoint) => {
                const v = root._posToValue(eventPoint.position.x)
                root.value = v
                root.moved(v)
                root.committed(v)
            }
        }
    }

    // Positions come from the track's own coordinate space, not the root's —
    // the icon and readout occupy root width that the track does not.
    function _posToValue(x) {
        if (track.width <= 0) return 0
        return Math.max(0, Math.min(root.maxValue, (x / track.width) * root.maxValue))
    }
}
