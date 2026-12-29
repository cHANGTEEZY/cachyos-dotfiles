import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Widgets
import "../components"
import "../themes"

// Album art, title, artist and transport controls for the current player.
// Shared by the control center and the menu bar's Now Playing menu.
Item {
    id: row

    // Whatever is playing, otherwise the first player that is open.
    readonly property var player: {
        const players = Mpris.players.values
        for (let i = 0; i < players.length; i++) {
            if (players[i].isPlaying) return players[i]
        }
        return players.length > 0 ? players[0] : null
    }

    implicitHeight: 44

    ClippingRectangle {
        id: art
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: 44
        height: 44
        radius: Material3.glassRadius(8)
        color: Material3.glassFill(0.1)

        Image {
            anchors.fill: parent
            source: row.player && row.player.trackArtUrl ? row.player.trackArtUrl : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize.width: 88
        }
        Icon {
            anchors.centerIn: parent
            visible: !row.player || !row.player.trackArtUrl
            name: "music_note"
            size: 20
            color: Material3.glassDim
        }
    }

    Column {
        anchors.left: art.right
        anchors.leftMargin: 10
        anchors.right: transport.left
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        Text {
            width: parent.width
            text: row.player && row.player.trackTitle ? row.player.trackTitle : "Nothing playing"
            color: Material3.glassInk
            font.family: Material3.fontFamily
            font.pixelSize: 13
            font.weight: Font.Medium
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }
        Text {
            width: parent.width
            text: row.player ? (row.player.trackArtist || row.player.identity || "") : ""
            color: Material3.glassDim
            font.family: Material3.fontFamily
            font.pixelSize: 11
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }
    }

    Row {
        id: transport
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4

        RoundButton {
            iconName: "skip_prev"
            onTapped: row.player && row.player.previous()
        }
        RoundButton {
            iconName: row.player && row.player.isPlaying ? "pause" : "play"
            onTapped: row.player && row.player.togglePlaying()
        }
        RoundButton {
            iconName: "skip_next"
            onTapped: row.player && row.player.next()
        }
    }
}
