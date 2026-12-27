import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets

PanelWindow {
    id: rail

    required property ListModel items
    required property bool onMonitor
    required property bool reduced
    readonly property int duration: reduced ? 0 : 290
    readonly property int cardWidth: Math.round(Math.max(158, Math.min(236, (screen?.width || 1600) * 0.112)))
    readonly property int pitch: Math.round(cardWidth * 0.65) + 30
    readonly property bool iconsOnly: Quickshell.env("STAGE_ICONS") === "1"

    visible: onMonitor && items.count > 0
    color: "transparent"
    anchors { left: true; top: true; bottom: true }
    implicitWidth: cardWidth + 48
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: visible ? cardWidth + 30 : 0
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell-stagemanager"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region { item: list }

    function handle(address) {
        if (iconsOnly || !visible || !address) return null
        const id = address.toLowerCase().replace(/^0x/, "")
        for (const win of Hyprland.toplevels.values) {
            if (String(win.address).toLowerCase().replace(/^0x/, "") === id)
                return win.wayland || null
        }
        return null
    }

    ListView {
        id: list
        anchors.centerIn: parent
        height: Math.max(0, Math.min(parent.height - 32, rail.items.count * rail.pitch))
        width: parent.width
        model: rail.onMonitor ? rail.items : null
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        currentIndex: -1
        Behavior on height { NumberAnimation { duration: rail.duration; easing.type: Easing.OutCubic } }

        add: Transition {
            NumberAnimation { properties: "opacity"; from: 0; to: 1; duration: rail.duration * 0.67 }
            NumberAnimation { properties: "x"; from: -54; to: 0; duration: rail.duration; easing.type: Easing.OutCubic }
            NumberAnimation { properties: "scale"; from: 0.78; to: 1; duration: rail.duration; easing.type: Easing.OutCubic }
        }
        populate: add
        remove: Transition {
            NumberAnimation { property: "opacity"; to: 0; duration: rail.duration * 0.62 }
            NumberAnimation { property: "x"; to: 84; duration: rail.duration * 0.7; easing.type: Easing.OutCubic }
        }
        displaced: Transition {
            NumberAnimation { property: "y"; duration: rail.duration; easing.type: Easing.OutCubic }
        }
        move: displaced

        delegate: Item {
            id: card
            required property string address
            required property string app
            required property int depth
            width: list.width
            height: rail.pitch
            readonly property var entry: DesktopEntries.heuristicLookup(app) || DesktopEntries.byId(app)
            readonly property string icon: entry?.icon ? Quickshell.iconPath(entry.icon, true) : ""
            readonly property string label: entry?.name || app
            readonly property real tilt: Math.max(-1, Math.min(1,
                (y + height / 2 - list.contentY - list.height / 2) / height))
            property real lift: pointer.hovered ? 1 : 0
            Behavior on lift { NumberAnimation { duration: rail.duration * 0.72; easing.type: Easing.OutCubic } }

            Item {
                id: face
                x: 18 + 5 * card.lift
                y: 12
                width: rail.cardWidth
                height: rail.pitch - 32
                scale: tap.pressed ? 0.95 : 1 + 0.035 * card.lift
                Behavior on scale { NumberAnimation { duration: rail.duration * 0.4 } }
                transform: Rotation {
                    origin.x: face.width / 2
                    origin.y: face.height / 2 - card.tilt * face.height * 0.9
                    axis { x: 0; y: 1; z: 0 }
                    angle: 29 - 25 * card.lift
                }

                Repeater {
                    model: Math.min(2, Math.max(0, card.depth - 1))
                    Rectangle {
                        required property int index
                        x: (index + 1) * 6
                        y: -(index + 1) * 5
                        width: face.width
                        height: face.height
                        z: -index - 1
                        radius: 12
                        color: "#b54c5362"
                        border.color: "#60ffffff"
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    anchors.topMargin: 7
                    anchors.bottomMargin: -5
                    color: "#4d000000"
                    radius: 13
                }
                ClippingRectangle {
                    anchors.fill: parent
                    radius: 12
                    color: "#ed22252c"
                    border.width: 1
                    border.color: pointer.hovered ? "#dcffffff" : "#56ffffff"

                    Loader {
                        id: capture
                        anchors.fill: parent
                        active: !rail.iconsOnly && rail.visible && card.y + card.height > list.contentY
                                && card.y < list.contentY + list.height
                        readonly property bool ready: !!item?.hasContent
                        sourceComponent: ScreencopyView {
                            captureSource: rail.handle(card.address)
                            paintCursor: false
                            live: captureSource !== null
                        }
                    }

                    Image {
                        anchors.centerIn: parent
                        visible: !capture.ready
                        source: card.icon
                        sourceSize: Qt.size(100, 100)
                        width: 46
                        height: 46
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: !capture.ready && !card.icon
                        text: card.label.slice(0, 1).toUpperCase()
                        font.pixelSize: 32
                        color: "white"
                    }
                }
            }

            Image {
                x: 10
                anchors.bottom: face.bottom
                anchors.bottomMargin: -8
                width: Math.round(rail.cardWidth * 0.21)
                height: width
                sourceSize: Qt.size(112, 112)
                source: card.icon
                visible: capture.ready
                mipmap: true
            }
            Rectangle {
                anchors.bottom: face.bottom
                anchors.horizontalCenter: face.horizontalCenter
                anchors.bottomMargin: -10
                color: "#e1262629"
                radius: 9
                height: 22
                width: Math.min(face.width - 40, caption.implicitWidth + 18)
                opacity: !capture.ready || !card.icon ? 1 : card.lift
                Text {
                    id: caption
                    anchors.centerIn: parent
                    width: parent.width - 12
                    elide: Text.ElideRight
                    horizontalAlignment: Text.AlignHCenter
                    text: card.label
                    color: "white"
                    font.pixelSize: 12
                }
            }
            HoverHandler { id: pointer; cursorShape: Qt.PointingHandCursor }
            TapHandler {
                id: tap
                onTapped: Quickshell.execDetached(["qs", "-c", "liquid-glass", "ipc", "call",
                                                  "stagemanager", "select", card.address])
            }
        }
    }
}
