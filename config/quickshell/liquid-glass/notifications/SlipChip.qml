import QtQuick
import "../themes"

// A notification waiting under the slip: app and summary, one line.
// Click it to bring it up onto the slip.
Rectangle {
    id: chip
    property var entry: null
    property string label: entry ? (entry.appName || "Notification") + "  ·  " + (entry.summary || "") : ""
    property color warm: "#e8a49c"
    property color glassColor: "transparent"
    signal clicked()

    readonly property bool critical: entry && entry.urgency === 2
    width: Math.min(220, text.implicitWidth + 28)
    height: 30
    radius: 15
    color: glassColor
    border.width: 1
    border.color: critical ? Material3.withAlpha(warm, 0.5)
                           : Material3.withAlpha(Material3.on.surface, hover.hovered ? 0.2 : 0.09)
    Behavior on border.color { ColorAnimation { duration: Material3.durationShort } }

    // Each chip arrives with a small spring.
    scale: 0.85
    opacity: 0
    Component.onCompleted: { scale = 1; opacity = 1 }
    Behavior on scale { SpringAnimation { spring: 5; damping: 0.4; epsilon: 0.005 } }
    Behavior on opacity { NumberAnimation { duration: 180 } }

    HoverHandler { id: hover }
    TapHandler { onTapped: chip.clicked() }

    Text {
        id: text
        anchors.verticalCenter: parent.verticalCenter
        x: 14
        width: parent.width - 28
        text: chip.label
        elide: Text.ElideRight
        color: chip.critical ? chip.warm : Material3.withAlpha(Material3.on.surface, 0.78)
        font.family: Material3.fontFamily
        font.pixelSize: 12
    }
}
