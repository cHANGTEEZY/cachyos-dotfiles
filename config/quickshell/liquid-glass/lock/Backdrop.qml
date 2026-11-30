import QtQuick
import QtQuick.Effects
import Quickshell.Io

// The current wallpaper of one screen (asked from awww), blurred and dimmed.
// Shared by the lock screen and the welcome. Retries a few times, since at
// login awww may not be answering yet; until then it's plain near-black.
Item {
    id: root

    property string screenName: ""
    property string wallpaper: ""
    property int tries: 0

    Process {
        id: query
        running: true
        command: ["awww", "query"]
        stdout: StdioCollector {
            onStreamFinished: {
                let any = ""
                for (const l of text.split("\n")) {
                    const m = l.match(/^:?\s*([^:]+):.*image:\s*(.+)$/)
                    if (!m) continue
                    if (!any) any = m[2].trim()
                    if (m[1].trim() === root.screenName) { root.wallpaper = m[2].trim(); return }
                }
                root.wallpaper = any
                if (any === "" && root.tries < 6) retry.start()
            }
        }
    }
    Timer {
        id: retry
        interval: 500
        onTriggered: { root.tries++; query.running = true }
    }

    Rectangle { anchors.fill: parent; color: "#07070a" }
    Image {
        id: wall
        anchors.fill: parent
        source: root.wallpaper !== "" ? "file://" + root.wallpaper : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize: Qt.size(Math.round(root.width / 2), Math.round(root.height / 2))
        visible: false
    }
    MultiEffect {
        anchors.fill: parent
        source: wall
        blurEnabled: true
        blur: 1.0
        blurMax: 64
        brightness: -0.18
        saturation: -0.15
        opacity: wall.status === Image.Ready ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 500 } }
    }
    Rectangle { anchors.fill: parent; color: Qt.rgba(0, 0, 0, 0.18) }
}
