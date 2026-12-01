import QtQuick
import "../components"

// The macOS control-center slider: a pill track whose light fill ends in a
// round knob, with the icon sitting inside the fill at the left.
//
// `value` is driven from outside through a Binding that pauses while
// `dragging`, the same way MSlider is used. `moved` fires on every step of a
// drag and `committed` once on release, for backends too slow to follow it.
Item {
    id: root

    property real value: 0
    property real maxValue: 1
    property string iconName: ""
    readonly property bool dragging: area.pressed

    signal moved(real value)
    signal committed(real value)

    implicitHeight: 26

    readonly property real _frac: maxValue > 0 ? Math.max(0, Math.min(1, value / maxValue)) : 0
    // The knob's left edge travels this far; the fill always covers the knob.
    readonly property real _travel: Math.max(1, width - height)

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Qt.rgba(1, 1, 1, 0.14)
    }

    Rectangle {
        width: root._frac * root._travel + root.height
        height: parent.height
        radius: height / 2
        color: "#ececf0"
    }

    Rectangle {
        x: root._frac * root._travel
        width: root.height
        height: root.height
        radius: height / 2
        color: "#ffffff"
        border.width: 1
        border.color: Qt.rgba(0, 0, 0, 0.2)
    }

    Icon {
        visible: root.iconName !== ""
        x: 6
        anchors.verticalCenter: parent.verticalCenter
        name: root.iconName
        size: 14
        fill: true
        color: "#48484a"
    }

    MouseArea {
        id: area
        anchors.fill: parent
        preventStealing: true

        function follow(x) {
            const frac = Math.max(0, Math.min(1, (x - root.height / 2) / root._travel))
            root.value = frac * root.maxValue
            root.moved(root.value)
        }

        onPressed: (mouse) => follow(mouse.x)
        onPositionChanged: (mouse) => { if (pressed) follow(mouse.x) }
        onReleased: root.committed(root.value)
    }
}
