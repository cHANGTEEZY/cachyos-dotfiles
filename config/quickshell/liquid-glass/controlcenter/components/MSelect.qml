import QtQuick
import Quickshell
import "../../components"
import "../../themes"

// M3 dropdown select — a tonal pill showing the current value; tapping
// expands an inline popup list of options (mirrors DevicePicker's animated
// inline-list pattern rather than a native popup, to stay self-contained).
Item {
    id: root

    property var options: []        // list<string>
    property int currentIndex: 0
    property real popupWidth: width
    signal selected(int index)

    readonly property string currentLabel: options.length > currentIndex ? options[currentIndex] : ""

    implicitHeight: 40
    implicitWidth: 200

    Surface {
        id: pill
        anchors.fill: parent
        radius: Material3.shapeMD
        restColor: Material3.surfaceContainerHighest

        StateLayer {
            anchors.fill: parent
            radius: pill.radius
            color: Material3.on.surfaceVariant
            onTapped: root._open = !root._open
        }

        Row {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: 14
            anchors.rightMargin: 10
            spacing: 8

            Text {
                width: parent.width - chevron.width - parent.spacing
                text: root.currentLabel
                color: Material3.on.surface
                font.family: Material3.fontFamily
                font.pixelSize: Material3.bodySize
                elide: Text.ElideRight
            }
            Icon {
                id: chevron
                anchors.verticalCenter: parent.verticalCenter
                name: root._open ? "expand_less" : "expand_more"
                size: 18
                color: Material3.on.surfaceVariant
            }
        }
    }

    property bool _open: false

    // A genuine top-level popup window anchored to `pill` via the
    // compositor's positioner protocol — tracks the anchor's position
    // continuously (unlike a one-time `mapToItem` snapshot) and completely
    // sidesteps QML sibling z-order/clipping inside the Flickable.
    PopupWindow {
        id: popup
        visible: root._open
        implicitWidth: root.popupWidth
        implicitHeight: Math.min(220, list.contentHeight + 8)
        color: "transparent"

        anchor {
            item: pill
            edges: Edges.Bottom | Edges.Left
            gravity: Edges.Bottom | Edges.Right
            margins.top: 4
        }

        Surface {
            id: popupSurface
            anchors.fill: parent
            radius: Material3.shapeMD
            restColor: Material3.surfaceContainerHigh
            clip: true

            ListView {
                id: list
                anchors.fill: parent
                anchors.margins: 4
                clip: true
                spacing: 1
                model: root.options
                interactive: contentHeight > height

                delegate: Item {
                    id: optRow
                    required property string modelData
                    required property int index
                    width: list.width
                    height: 36

                    Surface {
                        anchors.fill: parent
                        radius: Material3.shapeSM
                        tonal: optRow.index === root.currentIndex
                        restColor: "transparent"
                        tonalColor: Material3.primaryContainer

                        StateLayer {
                            anchors.fill: parent
                            radius: Material3.shapeSM
                            color: optRow.index === root.currentIndex ? Material3.on.primaryContainer : Material3.on.surfaceVariant
                            onTapped: {
                                root.currentIndex = optRow.index
                                root.selected(optRow.index)
                                root._open = false
                            }
                        }

                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            text: optRow.modelData
                            color: optRow.index === root.currentIndex ? Material3.on.primaryContainer : Material3.on.surface
                            font.family: Material3.fontFamily
                            font.pixelSize: Material3.bodySize
                        }
                    }
                }
            }
        }
    }
}
