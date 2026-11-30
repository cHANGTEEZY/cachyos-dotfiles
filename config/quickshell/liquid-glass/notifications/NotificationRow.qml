import QtQuick
import "../components"
import "../themes"

// A missed notification in a list (dock panel, Control Center): app and
// time on a small line, the summary, one line of body. Click to open it
// (the app's default action); the × on hover dismisses it.
Item {
    id: row

    property string appName: ""
    property string summary: ""
    property string body: ""
    property real time: 0
    property int urgency: 1

    signal activated()
    signal dismissed()

    readonly property bool critical: urgency === 2
    readonly property color warm: Material3.darkMode ? "#e8a49c" : "#b4473b"

    implicitHeight: col.implicitHeight + 22

    function strip(s) {
        return (s || "").replace(/<br\s*\/?>/gi, " ").replace(/<[^>]+>/g, "")
            .replace(/&amp;/g, "&").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, "\"")
    }
    property real now: Date.now()
    Timer { interval: 30000; running: true; repeat: true; onTriggered: row.now = Date.now() }
    function ago(t) {
        const m = Math.floor((row.now - t) / 60000)
        if (!t || m < 1) return "now"
        if (m < 60) return m + " min"
        const h = Math.floor(m / 60)
        return h < 24 ? h + " h" : Math.floor(h / 24) + " d"
    }

    Rectangle {
        anchors.fill: parent
        radius: 14
        color: Material3.withAlpha(Material3.on.surface, hover.hovered ? 0.075 : 0.045)
        border.width: 1
        border.color: row.critical ? Material3.withAlpha(row.warm, 0.45)
                                   : Material3.withAlpha(Material3.on.surface, 0.07)
        Behavior on color { ColorAnimation { duration: Material3.durationShort } }
    }

    HoverHandler { id: hover }
    TapHandler { onTapped: row.activated() }

    Column {
        id: col
        x: 14
        y: 11
        width: parent.width - 14 - 44
        spacing: 2
        Text {
            width: parent.width
            elide: Text.ElideRight
            text: (row.appName || "Notification") + "  ·  " + row.ago(row.time)
            color: row.critical ? row.warm : Material3.on.surfaceVariant
            font.family: Material3.fontFamily
            font.pixelSize: 11
        }
        Text {
            width: parent.width
            elide: Text.ElideRight
            text: row.strip(row.summary)
            color: Material3.on.surface
            font.family: Material3.fontFamily
            font.pixelSize: 14
        }
        Text {
            width: parent.width
            visible: text !== ""
            elide: Text.ElideRight
            text: row.strip(row.body)
            color: Material3.withAlpha(Material3.on.surface, 0.62)
            font.family: Material3.fontFamily
            font.pixelSize: 12
        }
    }

    // Dismiss, shown on hover.
    Rectangle {
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        width: 28
        height: 28
        radius: 14
        color: Material3.withAlpha(Material3.on.surface, xHover.hovered ? 0.12 : 0.06)
        opacity: hover.hovered ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Material3.durationShort } }
        HoverHandler { id: xHover }
        TapHandler { onTapped: row.dismissed() }
        Icon {
            anchors.centerIn: parent
            name: "close"
            size: 14
            color: Material3.on.surfaceVariant
        }
    }
}
