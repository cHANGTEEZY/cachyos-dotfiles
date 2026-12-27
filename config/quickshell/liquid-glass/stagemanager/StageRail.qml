import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets

PanelWindow {
    id: rail

    required property ListModel items
    required property bool onMonitor
    required property bool reduced
    property var previews: ({})
    readonly property int duration: reduced ? 0 : 200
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
            required property string previewKey
            required property string app
            required property int depth
            width: list.width
            height: rail.pitch
            readonly property var entry: DesktopEntries.heuristicLookup(app) || DesktopEntries.byId(app)
            readonly property string icon: entry?.icon ? Quickshell.iconPath(entry.icon, true) : ""
            readonly property string label: entry?.name || app
            readonly property string previewPath: (!rail.iconsOnly && rail.previews && rail.previews[card.previewKey])
                                                  ? rail.previews[card.previewKey] : ""
            property string wantPreview: ""
            property string url0: ""
            property string url1: ""
            property int front: 0
            property bool previewReady: false
            readonly property real tilt: Math.max(-1, Math.min(1,
                (y + height / 2 - list.contentY - list.height / 2) / height))
            property real lift: pointer.hovered ? 1 : 0
            Behavior on lift { NumberAnimation { duration: rail.duration * 0.72; easing.type: Easing.OutCubic } }

            function showPreview(url) {
                if (!url) {
                    wantPreview = ""
                    previewReady = false
                    url0 = ""
                    url1 = ""
                    front = 0
                    return
                }
                wantPreview = url
                if (!previewReady) {
                    front = 0
                    url0 = url
                    return
                }
                if (front === 0 && url0 !== url) url1 = url
                else if (front === 1 && url1 !== url) url0 = url
            }

            onPreviewPathChanged: showPreview(previewPath ? "file://" + previewPath : "")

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

                Item {
                    id: plate
                    x: -14
                    y: -12
                    width: face.width + 28
                    height: face.height + 26
                    layer.enabled: true
                    layer.smooth: true
                    layer.mipmap: true
                    layer.samples: 4
                    layer.textureSize: Qt.size(Math.max(1, Math.ceil(plate.width * 2)),
                                               Math.max(1, Math.ceil(plate.height * 2)))

                    Repeater {
                        model: Math.min(2, Math.max(0, card.depth - 1))
                        Rectangle {
                            required property int index
                            x: 14 + (index + 1) * 6
                            y: 12 - (index + 1) * 5
                            width: face.width
                            height: face.height
                            z: -index - 1
                            radius: 12
                            color: "#b54c5362"
                            border.width: 1
                            border.color: "#b3ffffff"
                            antialiasing: true
                        }
                    }

                    Rectangle {
                        x: 14
                        y: 19
                        width: face.width
                        height: face.height
                        color: "#4d000000"
                        radius: 13
                        antialiasing: true
                    }
                    ClippingRectangle {
                        x: 14
                        y: 12
                        width: face.width
                        height: face.height
                        radius: 12
                        color: "#ed22252c"
                        antialiasing: true
                        border.width: 1
                        border.pixelAligned: false
                        border.color: pointer.hovered ? "#f2ffffff" : "#ccffffff"

                        Image {
                            width: parent.width
                            height: parent.height
                            opacity: card.previewReady && card.front === 0 ? 1 : 0
                            source: card.url0
                            fillMode: Image.PreserveAspectCrop
                            horizontalAlignment: Image.AlignHCenter
                            verticalAlignment: Image.AlignTop
                            sourceSize.width: rail.cardWidth * 2
                            asynchronous: true
                            cache: true
                            mipmap: true
                            smooth: true
                            onStatusChanged: {
                                if (status === Image.Ready && card.wantPreview !== "" && source == card.wantPreview) {
                                    card.front = 0
                                    card.previewReady = true
                                }
                            }
                        }
                        Image {
                            width: parent.width
                            height: parent.height
                            opacity: card.previewReady && card.front === 1 ? 1 : 0
                            source: card.url1
                            fillMode: Image.PreserveAspectCrop
                            horizontalAlignment: Image.AlignHCenter
                            verticalAlignment: Image.AlignTop
                            sourceSize.width: rail.cardWidth * 2
                            asynchronous: true
                            cache: true
                            mipmap: true
                            smooth: true
                            onStatusChanged: {
                                if (status === Image.Ready && card.wantPreview !== "" && source == card.wantPreview) {
                                    card.front = 1
                                    card.previewReady = true
                                }
                            }
                        }
                        Image {
                            anchors.centerIn: parent
                            visible: !card.previewReady
                            source: card.icon
                            sourceSize: Qt.size(100, 100)
                            width: 46
                            height: 46
                            smooth: true
                            mipmap: true
                        }
                        Text {
                            anchors.centerIn: parent
                            visible: !card.previewReady && !card.icon
                            text: card.label.slice(0, 1).toUpperCase()
                            font.pixelSize: 32
                            color: "white"
                        }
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
                visible: card.previewReady
                mipmap: true
                smooth: true
            }
            Rectangle {
                anchors.bottom: face.bottom
                anchors.horizontalCenter: face.horizontalCenter
                anchors.bottomMargin: -10
                color: "#e1262629"
                radius: 9
                height: 22
                antialiasing: true
                width: Math.min(face.width - 40, caption.implicitWidth + 18)
                opacity: !card.previewReady || !card.icon ? 1 : card.lift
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
