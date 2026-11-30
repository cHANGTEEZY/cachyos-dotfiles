import QtQuick
import "../../components"
import "../../themes"

// A card on the Control Center home: visible glass at rest (a fill, a thin
// outline and a faint chrome edge), so the layout reads even without the
// pointer over it. If `sectionId` is set, its title row opens that section.
Rectangle {
    id: root

    property string title: ""
    property string iconName: ""
    property string sectionId: ""
    signal opened(string id)
    default property alias content: body.data

    implicitHeight: body.implicitHeight + head.height + 22
    radius: 20
    color: Material3.withAlpha(Material3.on.surface, Material3.darkMode ? 0.055 : 0.04)
    border.width: 1
    border.color: Material3.withAlpha(Material3.on.surface, 0.08)

    Item {
        id: head
        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
        height: 48
        Rectangle {
            anchors.fill: parent; anchors.margins: 6
            radius: 14
            color: Material3.on.surface
            opacity: root.sectionId !== "" && headHover.hovered ? 0.06 : 0
            Behavior on opacity { NumberAnimation { duration: Material3.durationShort } }
        }
        Row {
            anchors.left: parent.left; anchors.leftMargin: 18
            anchors.verticalCenter: parent.verticalCenter
            spacing: 9
            Icon { name: root.iconName; size: 17; visible: root.iconName !== ""; anchors.verticalCenter: parent.verticalCenter }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.title
                color: Material3.on.surface
                font.family: Material3.fontFamily
                font.pixelSize: Material3.bodySize + 1
            }
        }
        Icon {
            visible: root.sectionId !== ""
            anchors.right: parent.right; anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            name: "chevron_right"; size: 16
            color: headHover.hovered ? Material3.on.surface : Material3.on.surfaceVariant
        }
        HoverHandler { id: headHover; enabled: root.sectionId !== ""; cursorShape: Qt.PointingHandCursor }
        TapHandler { enabled: root.sectionId !== ""; onTapped: root.opened(root.sectionId) }
    }

    Column {
        id: body
        anchors.left: parent.left; anchors.right: parent.right; anchors.top: head.bottom
        anchors.leftMargin: 18; anchors.rightMargin: 18
        spacing: 10
    }

    ChromeEdge { radius: root.radius; restIntensity: 0.3 }
}
