import QtQuick
import "../components"
import "../themes"
import "../services"

// Persistent notification list for the expanded Shade. Collapses to ~0
// height when empty and grows (capped) as entries arrive.
//
// The header is a labelled bezel rather than a plain caption: a bracketed
// title with a live count on the left and a destructive "clear" on the
// right, so the section reads as an instrument panel like the rest.
Item {
    id: root

    readonly property var entries: NotificationStore.notifications
    readonly property bool hasEntries: entries.length > 0
    readonly property real _listHeight: Math.min(280, list.contentHeight)

    width: parent ? parent.width : 0
    implicitHeight: hasEntries ? (headerRow.implicitHeight + _listHeight + column.spacing + 16) : 0
    clip: true

    Behavior on implicitHeight {
        NumberAnimation { duration: Material3.durationMedium; easing.type: Easing.OutCubic }
    }

    Column {
        id: column
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 8
        visible: root.hasEntries

        Item {
            id: headerRow
            width: parent.width
            implicitHeight: visible ? 22 : 0
            visible: root.hasEntries

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "[ NOTIFICATIONS ]"
                    color: Material3.tertiary
                    font.family: Material3.fontFamilyMono
                    font.pixelSize: Material3.labelSize
                    font.weight: Font.Bold
                    font.letterSpacing: 1.3
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    // Zero-padded so the header does not reflow as the count
                    // crosses ten.
                    text: (root.entries.length < 10 ? "0" : "") + root.entries.length
                    color: Material3.primary
                    font.family: Material3.fontFamilyMono
                    font.pixelSize: Material3.labelSize
                    font.weight: Font.Bold
                }
            }

            Row {
                id: clearAction
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "delete_sweep"
                    size: 15
                    color: Material3.on.surfaceVariant
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "CLEAR"
                    color: Material3.on.surfaceVariant
                    font.family: Material3.fontFamilyMono
                    font.pixelSize: Material3.labelSize
                    font.weight: Font.Bold
                    font.letterSpacing: 1.1
                }
            }

            StateLayer {
                anchors.fill: clearAction
                anchors.margins: -6
                radius: Material3.shapeSM
                color: Material3.on.surfaceVariant
                onTapped: NotificationStore.clearAll()
            }
        }

        ListView {
            id: list
            width: parent.width
            height: root._listHeight
            clip: true
            spacing: 8
            model: root.entries
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds

            delegate: NotificationCard {
                id: cardDelegate
                required property var modelData
                entry: modelData
                mode: "list"
            }
        }
    }

    Text {
        anchors.centerIn: parent
        visible: !root.hasEntries
        text: "// no notifications"
        color: Material3.outline
        font.family: Material3.fontFamilyMono
        font.pixelSize: Material3.labelSize
    }
}
