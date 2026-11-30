import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import "../components"
import "../themes"

// M3 media card — shown only while something is playing. Album glyph,
// marquee-able title/artist, and transport IconButtons bound straight to
// the active MprisPlayer.
Item {
    id: root

    readonly property var player: Mpris.players.values.length > 0 ? Mpris.players.values[0] : null
    visible: player !== null
    implicitHeight: visible ? 84 : 0

    Behavior on implicitHeight {
        NumberAnimation { duration: Material3.durationMedium; easing.type: Easing.OutCubic }
    }

    Surface {
        anchors.fill: parent
        radius: Material3.shapeXL
        restColor: Material3.surfaceContainerHigh
        visible: root.visible

        Row {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 14

            Surface {
                width: 56
                height: 56
                radius: Material3.shapeMD
                restColor: Material3.tertiaryContainer
                anchors.verticalCenter: parent.verticalCenter

                Icon {
                    anchors.centerIn: parent
                    name: "album"
                    size: 28
                    color: Material3.on.tertiaryContainer
                }
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 56 - 56 * 3 - parent.spacing * 4
                spacing: 4

                Text {
                    width: parent.width
                    text: root.player ? root.player.trackTitle : ""
                    color: Material3.on.surface
                    font.family: Material3.fontFamily
                    font.pixelSize: Material3.bodySize
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Text {
                    width: parent.width
                    text: root.player ? root.player.trackArtist : ""
                    color: Material3.on.surfaceVariant
                    font.family: Material3.fontFamily
                    font.pixelSize: Material3.labelSize
                    elide: Text.ElideRight
                }
            }

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                IconButton {
                    iconName: "skip_prev"
                    diameter: 40
                    accent: Material3.on.surfaceVariant
                    onClicked: root.player && root.player.previous()
                }
                IconButton {
                    iconName: root.player && root.player.isPlaying ? "pause" : "play"
                    diameter: 48
                    checked: true
                    onClicked: root.player && root.player.togglePlaying()
                }
                IconButton {
                    iconName: "skip_next"
                    diameter: 40
                    accent: Material3.on.surfaceVariant
                    onClicked: root.player && root.player.next()
                }
            }
        }
    }
}
