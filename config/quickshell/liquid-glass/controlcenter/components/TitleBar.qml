import QtQuick
import "../../components"
import "../../themes"

// Custom titlebar for the chrome-less FloatingWindow: a terminal-style
// path readout, a search field that filters the nav list, a light/dark
// toggle, and window controls. Drag-to-move via `window.startSystemMove()`.
//
// The window controls are square glyph buttons rather than the three round
// dots this used to have — the dots read as macOS, which is the one visual
// idiom most at odds with the rest of the look.
Item {
    id: root

    required property var window
    property string searchText: ""
    signal searchChanged(string text)

    implicitHeight: 56

    Rectangle {
        anchors.fill: parent
        color: Material3.surfaceContainer

        // Lit rule under the header, echoing the bar's neon edge.
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 1
            color: Material3.withAlpha(Material3.primary, 0.45)
        }
    }

    // Drag-to-move grab area
    DragHandler {
        target: null
        onActiveChanged: if (active) root.window.startSystemMove()
    }

    Row {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: 18
        anchors.rightMargin: 14
        spacing: 14

        // Logo + title
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10

            Rectangle {
                width: 30; height: 30
                radius: Material3.shapeSM
                color: "transparent"
                border.width: 1
                border.color: Material3.primary
                anchors.verticalCenter: parent.verticalCenter

                Icon {
                    anchors.centerIn: parent
                    name: "tune"
                    size: 16
                    color: Material3.primary
                }
            }
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 0

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "sys://"
                    color: Material3.tertiary
                    font.family: Material3.fontFamilyMono
                    font.pixelSize: Material3.titleSize
                    font.weight: Font.Bold
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "control"
                    color: Material3.primary
                    font.family: Material3.fontFamilyMono
                    font.pixelSize: Material3.titleSize
                    font.weight: Font.Bold
                    font.letterSpacing: 1.2
                }
                // Blinking block cursor — the one piece of motion in the
                // header, and what sells it as a console prompt.
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 8; height: 16
                    color: Material3.primary
                    opacity: 0.9

                    SequentialAnimation on opacity {
                        loops: Animation.Infinite
                        running: !Material3.reduceMotion
                        NumberAnimation { from: 0.9; to: 0.0; duration: 600 }
                        PauseAnimation { duration: 120 }
                        NumberAnimation { from: 0.0; to: 0.9; duration: 60 }
                        PauseAnimation { duration: 500 }
                    }
                }
            }
        }

        // Search field
        Surface {
            id: searchField
            anchors.verticalCenter: parent.verticalCenter
            width: 260
            height: 34
            radius: Material3.shapeSM
            restColor: Material3.surfaceContainerLowest
            borderColorRest: searchInput.activeFocus
                ? Material3.primary : Material3.outlineVariant

            Row {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                spacing: 8

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "/"
                    color: Material3.primary
                    font.family: Material3.fontFamilyMono
                    font.pixelSize: Material3.bodySize
                    font.weight: Font.Bold
                }

                TextInput {
                    id: searchInput
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 16 - parent.spacing
                    color: Material3.on.surface
                    font.family: Material3.fontFamilyMono
                    font.pixelSize: Material3.bodySize
                    clip: true

                    onTextChanged: {
                        root.searchText = text
                        root.searchChanged(text)
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: searchInput.text.length === 0
                        text: "filter…"
                        color: Material3.outline
                        font.family: Material3.fontFamilyMono
                        font.pixelSize: Material3.bodySize
                    }
                }
            }
        }

        Item { width: 1; height: 1 }  // spacer (Row stretches via implicit sizing)

        // Theme toggle + window controls. The toggle is a WindowButton too:
        // as a round 38px IconButton it was half again the size of the three
        // squares next to it and the odd one out in a squared-off titlebar.
        // The extra gap keeps it from reading as a fourth window control.
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            WindowButton {
                anchors.verticalCenter: parent.verticalCenter
                iconName: Material3.darkMode ? "dark_mode" : "light_mode"
                accent: Material3.primary
                onTapped: Material3.toggleDark()
            }

            Item { width: 8; height: 1 }

            WindowButton {
                anchors.verticalCenter: parent.verticalCenter
                glyph: "\u2500"
                accent: Material3.on.surfaceVariant
                onTapped: root.window.minimized = true
            }
            WindowButton {
                anchors.verticalCenter: parent.verticalCenter
                glyph: "\u25a1"
                accent: Material3.on.surfaceVariant
                onTapped: root.window.maximized = !root.window.maximized
            }
            WindowButton {
                anchors.verticalCenter: parent.verticalCenter
                glyph: "\u00d7"
                accent: Material3.error
                onTapped: Qt.quit()
            }
        }
    }
}
