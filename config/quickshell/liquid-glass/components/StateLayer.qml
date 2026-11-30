import QtQuick
import "../themes"

// M3 "state layer": a tonal overlay whose opacity ramps on hover/press.
// Drop into any interactive surface; drives `hovered`/`pressed` outward
// so parents can react (e.g. swap icon fill) without re-deriving state.
Item {
    id: root
    anchors.fill: parent

    property color color: Material3.on.surface
    property real radius: 0
    readonly property alias hovered: hover.hovered
    readonly property alias pressed: tap.pressed

    signal tapped()

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: root.color
        opacity: tap.pressed ? Material3.statePress
               : hover.hovered ? Material3.stateHover
               : 0

        Behavior on opacity {
            NumberAnimation {
                duration: Material3.durationShort
                easing.type: Easing.OutCubic
            }
        }
    }

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }

    TapHandler {
        id: tap
        onTapped: root.tapped()
    }
}
