import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking
import "../components"
import "../services"
import "../shade"
import "../themes"

// The menu bar's control center, laid out like the macOS one: a connectivity
// group beside a Do Not Disturb tile, then Display, Sound and Now Playing.
// Every control drives a service the shell already has.
Rectangle {
    id: card

    property var screen
    // How far open the card is, 0..1: the bar scales and fades it with this.
    property real show: 1

    // Brightness is read over DDC, which is slow, so the bar asks for it when
    // the panel opens instead of polling.
    function refresh() { brightness.refresh() }

    readonly property color accent: Material3.primary

    // A machine on a cable has no Wi-Fi adapter, and its radio still reads as on.
    readonly property bool wifiOn: ConnectivityService.wifiAvailable && Networking.wifiEnabled
    readonly property string wifiName: {
        const devices = Networking.devices ? Networking.devices.values : []
        for (let i = 0; i < devices.length; i++) {
            const nets = devices[i].networks ? devices[i].networks.values : []
            for (let j = 0; j < nets.length; j++) {
                if (nets[j].connected) return nets[j].name
            }
        }
        return ""
    }

    readonly property bool btOn: Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.enabled : false
    readonly property string btName: {
        const devices = Bluetooth.devices ? Bluetooth.devices.values : []
        for (let i = 0; i < devices.length; i++) {
            if (devices[i].connected) return devices[i].name || devices[i].deviceName
        }
        return ""
    }

    width: 360
    height: content.implicitHeight + 24
    radius: Material3.glassRadius(20)
    color: Material3.glassTint
    border.width: 1
    border.color: Material3.glassBorder

    Glass { screen: card.screen; follow: card.show }

    // Clicks on the card stay on the card; the window behind it closes the panel.
    MouseArea { anchors.fill: parent }

    component Tile: Rectangle {
        radius: Material3.glassRadius(14)
        color: Material3.glassFill(0.07)
        border.width: 1
        border.color: Material3.glassFill(0.06)
    }

    // Inline components cannot see this file's ids, so they carry their own
    // colors instead of reading them off the card.
    component Heading: Text {
        color: Material3.glassInk
        font.family: Material3.fontFamily
        font.pixelSize: 13
        font.weight: Font.DemiBold
    }

    component Caption: Text {
        color: Material3.glassDim
        font.family: Material3.fontFamily
        font.pixelSize: 11
        elide: Text.ElideRight
        textFormat: Text.PlainText
    }

    // One line of the connectivity group: a round state icon, a name, and
    // what it is connected to.
    component ToggleRow: Item {
        id: row
        property string iconName: ""
        property string label: ""
        property string detail: ""
        property bool on: false
        signal toggled()

        width: parent ? parent.width : 0
        height: 46

        Rectangle {
            anchors.fill: parent
            radius: Material3.glassRadius(10)
            color: Material3.glassWash
            opacity: rowHover.hovered ? 0.06 : 0
        }

        Rectangle {
            id: dot
            anchors.left: parent.left
            anchors.leftMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            width: 30
            height: 30
            radius: 15
            color: row.on ? Material3.primary : Material3.glassFill(0.14)
            Behavior on color { ColorAnimation { duration: Material3.durationShort } }

            Icon {
                anchors.centerIn: parent
                name: row.iconName
                size: 16
                fill: true
                color: row.on ? Material3.on.primary : Material3.glassInk
            }
        }

        Column {
            anchors.left: dot.right
            anchors.leftMargin: 9
            anchors.right: parent.right
            anchors.rightMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1

            Heading {
                width: parent.width
                text: row.label
                font.weight: Font.Medium
                elide: Text.ElideRight
            }
            Caption {
                width: parent.width
                text: row.detail
            }
        }

        HoverHandler { id: rowHover }
        TapHandler { onTapped: row.toggled() }
    }

    Column {
        id: content
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 12
        spacing: 10

        Row {
            width: parent.width
            spacing: 10

            Tile {
                id: linkTile
                width: (parent.width - 10) / 2
                height: linkCol.implicitHeight + 12

                Column {
                    id: linkCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 6

                    ToggleRow {
                        iconName: card.wifiOn ? "wifi" : "wifi_off"
                        label: "Wi-Fi"
                        detail: !ConnectivityService.wifiAvailable ? "No adapter"
                            : !Networking.wifiEnabled ? "Off"
                            : card.wifiName !== "" ? card.wifiName : "Not connected"
                        on: card.wifiOn
                        onToggled: Networking.wifiEnabled = !Networking.wifiEnabled
                    }
                    ToggleRow {
                        iconName: card.btOn ? "bluetooth" : "bluetooth_disabled"
                        label: "Bluetooth"
                        detail: !Bluetooth.defaultAdapter ? "Not available"
                            : !card.btOn ? "Off"
                            : card.btName !== "" ? card.btName : "On"
                        on: card.btOn
                        onToggled: {
                            if (Bluetooth.defaultAdapter)
                                Bluetooth.defaultAdapter.enabled = !Bluetooth.defaultAdapter.enabled
                        }
                    }
                    ToggleRow {
                        iconName: "brightness_low"
                        label: "Night light"
                        detail: NightLight.enabled ? "On" : "Off"
                        on: NightLight.enabled
                        onToggled: NightLight.setEnabled(!NightLight.enabled)
                    }
                }
            }

            Tile {
                width: (parent.width - 10) / 2
                height: linkTile.height

                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: Material3.glassWash
                    opacity: dndHover.hovered ? 0.05 : 0
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.margins: 12
                    width: 34
                    height: 34
                    radius: 17
                    color: DndStore.active ? card.accent : Material3.glassFill(0.14)
                    Behavior on color { ColorAnimation { duration: Material3.durationShort } }

                    Icon {
                        anchors.centerIn: parent
                        name: "dark_mode"
                        size: 18
                        fill: true
                        color: DndStore.active ? Material3.on.primary : Material3.glassInk
                    }
                }

                Column {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: 12
                    spacing: 2

                    Heading {
                        width: parent.width
                        text: "Do Not Disturb"
                        font.weight: Font.Medium
                        wrapMode: Text.WordWrap
                    }
                    Caption {
                        width: parent.width
                        text: DndStore.active ? "On" : "Off"
                    }
                }

                HoverHandler { id: dndHover }
                TapHandler { onTapped: DndStore.toggle() }
            }
        }

        Tile {
            width: parent.width
            height: displayCol.implicitHeight + 24

            Column {
                id: displayCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 12
                spacing: 9

                Heading { text: "Display" }

                MacSlider {
                    id: displaySlider
                    width: parent.width
                    iconName: "brightness"
                    onCommitted: (v) => brightness.setBrightness(v)
                    Binding {
                        target: displaySlider
                        property: "value"
                        value: brightness.current
                        when: !displaySlider.dragging
                    }
                }
            }
        }

        Tile {
            width: parent.width
            height: soundCol.implicitHeight + 24

            Column {
                id: soundCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 12
                spacing: 9

                Item {
                    width: parent.width
                    height: soundHeading.implicitHeight

                    Heading { id: soundHeading; text: "Sound" }
                    Caption {
                        anchors.left: soundHeading.right
                        anchors.leftMargin: 12
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        horizontalAlignment: Text.AlignRight
                        text: AudioService.label(AudioService.defaultSink)
                    }
                }

                Row {
                    width: parent.width
                    spacing: 8

                    MacSlider {
                        id: soundSlider
                        width: parent.width - outputButton.width - parent.spacing
                        anchors.verticalCenter: parent.verticalCenter
                        iconName: AudioService.muted ? "volume_off"
                            : AudioService.volume > 0.5 ? "volume_up" : "volume_down"
                        onMoved: (v) => AudioService.setDefaultVolume(v)
                        Binding {
                            target: soundSlider
                            property: "value"
                            value: AudioService.volume
                            when: !soundSlider.dragging
                        }
                    }

                    // Shows where the sound is going; tapping it mutes.
                    RoundButton {
                        id: outputButton
                        iconName: AudioService.muted ? "volume_off" : AudioService.iconFor(AudioService.defaultSink)
                        lit: AudioService.muted
                        onTapped: AudioService.toggleMute(AudioService.defaultSink)
                    }
                }
            }
        }

        Tile {
            visible: nowPlaying.player !== null
            width: parent.width
            height: 68

            NowPlayingRow {
                id: nowPlaying
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
            }
        }
    }

    ChromeEdge { radius: card.radius; restIntensity: 0.35 }

    Brightness { id: brightness; screen: card.screen }
}
