import QtQuick
import "../themes"

// An action on a notification slip: a small glass pill.
Rectangle {
    id: pill
    property string text: ""
    property bool primary: false
    signal clicked()

    implicitWidth: label.implicitWidth + 30
    implicitHeight: 32
    radius: height / 2
    color: Material3.withAlpha(Material3.on.surface,
        (primary ? 0.14 : 0.06) + (hover.hovered ? 0.06 : 0) + (tap.pressed ? 0.04 : 0))
    border.width: 1
    border.color: Material3.withAlpha(Material3.on.surface, 0.1)
    Behavior on color { ColorAnimation { duration: Material3.durationShort } }
    scale: tap.pressed ? 0.96 : 1
    Behavior on scale { SpringAnimation { spring: 6; damping: 0.4; epsilon: 0.005 } }

    HoverHandler { id: hover }
    TapHandler { id: tap; onTapped: pill.clicked() }

    Text {
        id: label
        anchors.centerIn: parent
        text: pill.text
        color: Material3.on.surface
        font.family: Material3.fontFamily
        font.pixelSize: 13
    }
}
