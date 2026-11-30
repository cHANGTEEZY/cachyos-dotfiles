import QtQuick
import "../../components"
import "../../themes"

// Grouped left-rail navigation. The active item is marked by a lit leading
// edge and cyan label rather than a filled tonal pill — the same "this one is
// live" cue the bar and the connectivity rows use, so selection reads the
// same way everywhere. `filterText` hides non-matching entries.
Item {
    id: root

    // [{ group, items: [{ id, label, icon }] }]
    property var nav: []
    property string currentId: ""
    property string filterText: ""
    signal selected(string id)

    implicitWidth: 240

    Rectangle {
        anchors.fill: parent
        color: Material3.surfaceContainerLow

        // Divider between rail and content pane.
        Rectangle {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: 1
            color: Material3.outlineVariant
        }
    }

    Flickable {
        anchors.fill: parent
        anchors.margins: 12
        contentWidth: width
        contentHeight: groupsCol.implicitHeight
        clip: true

        Column {
            id: groupsCol
            width: parent.width
            spacing: 18

            Repeater {
                model: root.nav

                delegate: Column {
                    id: groupCol
                    required property var modelData
                    width: groupsCol.width
                    spacing: 2

                    readonly property var _filtered: groupCol.modelData.items.filter(it =>
                        root.filterText === "" || it.label.toLowerCase().includes(root.filterText.toLowerCase()))

                    visible: _filtered.length > 0

                    Text {
                        text: "// " + groupCol.modelData.group.toUpperCase()
                        color: Material3.tertiary
                        font.family: Material3.fontFamilyMono
                        font.pixelSize: Material3.labelSize
                        font.weight: Font.Bold
                        font.letterSpacing: 1.4
                        leftPadding: 10
                        bottomPadding: 6
                    }

                    Repeater {
                        model: groupCol._filtered

                        delegate: Item {
                            id: navItem
                            required property var modelData
                            width: groupCol.width
                            height: 44

                            readonly property bool active: navItem.modelData.id === root.currentId

                            Surface {
                                id: navSurface
                                anchors.fill: parent
                                radius: Material3.shapeSM
                                tonal: navItem.active
                                restColor: "transparent"
                                tonalColor: Material3.withAlpha(Material3.primary, 0.10)

                                StateLayer {
                                    anchors.fill: parent
                                    radius: Material3.shapeSM
                                    color: Material3.primary
                                    onTapped: root.selected(navItem.modelData.id)
                                }

                                // Lit leading edge on the active destination.
                                Rectangle {
                                    width: 2
                                    height: parent.height - 14
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: Material3.primary
                                    visible: navItem.active
                                }

                                Row {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 11

                                    Icon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        name: navItem.modelData.icon
                                        size: 17
                                        fill: navItem.active
                                        color: navItem.active
                                            ? Material3.primary : Material3.on.surfaceVariant
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: navItem.modelData.label
                                        color: navItem.active
                                            ? Material3.primary : Material3.on.surface
                                        font.family: Material3.fontFamilyMono
                                        font.pixelSize: Material3.bodySize
                                        font.weight: navItem.active ? Font.Bold : Font.Normal
                                    }
                                }

                                // Selection marker on the trailing edge, so the
                                // active row is legible even where the leading
                                // rule is clipped by the flickable.
                                Text {
                                    anchors.right: parent.right
                                    anchors.rightMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: navItem.active
                                    text: "\u25b8"
                                    color: Material3.primary
                                    font.family: Material3.fontFamilyMono
                                    font.pixelSize: Material3.labelSize
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
