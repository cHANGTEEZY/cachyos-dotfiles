import QtQuick
import "../components"
import "../themes"

// Small round icon button for the menu bar panels: transport controls and
// the sound output button. `lit` inverts it to show an active state.
Item {
    id: button

    property string iconName: ""
    property bool lit: false
    signal tapped()

    width: 28
    height: 28

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: button.lit ? Material3.glassInk : Material3.glassFill(buttonHover.hovered ? 0.2 : 0.12)
    }
    Icon {
        anchors.centerIn: parent
        name: button.iconName
        size: 16
        fill: true
        color: button.lit ? Material3.surface : Material3.glassInk
    }
    HoverHandler { id: buttonHover }
    TapHandler { onTapped: button.tapped() }
}
