import QtQuick
import "../components"
import "../themes"

// Android-style quick-settings tile: icon + label, container morphs between
// `surfaceContainerHighest` (off) and `primaryContainer` (on) with a spring
// radius/color shift — M3's "shape morph" selected feedback.
//
// Tiles that have an associated picker (Wi-Fi, Bluetooth) render as an M3
// "split button": the main body toggles on/off, and a separate chevron
// segment — divided by a thin vertical rule — opens the inline device picker.
Item {
    id: root

    property string iconName: "circle"
    property string label: ""
    property bool checked: false
    property bool showDropdown: false

    signal toggled()
    // Emitted when the dropdown chevron segment is tapped — lets the shade
    // reveal an inline picker (e.g. nearby Wi-Fi networks / Bluetooth
    // devices) below the grid without leaving it.
    signal longPressed()

    implicitWidth: 96
    implicitHeight: 64

    readonly property color _onColor: root.checked ? Material3.on.primaryContainer : Material3.on.surfaceVariant
    readonly property real _chevronW: root.showDropdown ? 36 : 0

    Surface {
        id: surface
        anchors.fill: parent
        tonal: root.checked
        restColor: Material3.surfaceContainerHighest
        tonalColor: Material3.primaryContainer
        radius: root.checked ? Material3.shapeMD : Material3.shapeLG

        Row {
            anchors.fill: parent

            // ── Main segment — icon + label, taps to toggle ──────
            Item {
                width: parent.width - root._chevronW
                height: parent.height

                StateLayer {
                    anchors.fill: parent
                    color: root._onColor
                    radius: surface.radius
                    onTapped: root.toggled()
                }

                Column {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: 14
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    spacing: 6

                    Icon {
                        name: root.iconName
                        fill: root.checked
                        size: 22
                        color: root._onColor
                    }

                    Text {
                        width: parent.width
                        text: root.label
                        color: root._onColor
                        font.family: Material3.fontFamily
                        font.pixelSize: Material3.labelSize
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }
                }
            }

            // ── Dropdown chevron segment — separated by a thin rule,
            // opens the inline device picker ──────────────────────
            Item {
                id: chevronSegment
                visible: root.showDropdown
                width: root._chevronW
                height: parent.height

                Rectangle {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: 2
                    height: parent.height * 0.5
                    radius: width / 2
                    color: Material3.withAlpha(root._onColor, 0.3)
                }

                StateLayer {
                    anchors.fill: parent
                    anchors.leftMargin: 4
                    color: root._onColor
                    radius: surface.radius
                    onTapped: root.longPressed()
                }

                Icon {
                    anchors.centerIn: parent
                    name: "expand_more"
                    size: 18
                    color: root._onColor
                }
            }
        }
    }
}
