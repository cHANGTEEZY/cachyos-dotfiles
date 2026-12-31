import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking
import "../components"
import "../services"
import "../shade"
import "../themes"

// The menu bar's control center, laid out like the macOS one: a connectivity
// group beside Do Not Disturb and Dark Mode, then Display, Sound and Now Playing.
// Every control drives a service the shell already has.
Rectangle {
    id: card

    property var screen
    // How far open the card is, 0..1: the bar scales and fades it with this.
    property real show: 1
    // Asks the bar to close the control center.
    signal dismiss()

    // The Sound tile's list of outputs. Closed again for the next time.
    property bool outputsOpen: false
    onShowChanged: if (show < 0.01) outputsOpen = false

    // Brightness is read over DDC, which is slow, so the bar asks for it when
    // the panel opens instead of polling.
    function refresh() { brightness.refresh() }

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

    // A tile that is one switch: a round state icon, a name, and its state.
    component ToggleTile: Tile {
        id: tile
        property string iconName: ""
        property string label: ""
        property string detail: ""
        property bool on: false
        signal toggled()

        width: parent ? parent.width : 0

        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Material3.glassWash
            opacity: tileHover.hovered ? 0.05 : 0
        }
        Rectangle {
            id: tileDot
            anchors.left: parent.left
            anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            width: 32
            height: 32
            radius: 16
            color: tile.on ? Material3.primary : Material3.glassFill(0.14)
            Behavior on color { ColorAnimation { duration: Material3.durationShort } }

            Icon {
                anchors.centerIn: parent
                name: tile.iconName
                size: 16
                fill: true
                color: tile.on ? Material3.on.primary : Material3.glassInk
            }
        }
        Column {
            anchors.left: tileDot.right
            anchors.leftMargin: 10
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1

            Heading {
                width: parent.width
                text: tile.label
                font.weight: Font.Medium
                wrapMode: Text.WordWrap
            }
            Caption {
                width: parent.width
                text: tile.detail
            }
        }
        HoverHandler { id: tileHover }
        TapHandler { onTapped: tile.toggled() }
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

            Column {
                width: (parent.width - 10) / 2
                spacing: 10

                ToggleTile {
                    height: (linkTile.height - 10) / 2
                    iconName: "dark_mode"
                    label: "Do Not Disturb"
                    detail: DndStore.active ? "On" : "Off"
                    on: DndStore.active
                    onToggled: DndStore.toggle()
                }
                // Recolors the whole desktop, like the theme switcher's L and
                // D keys. Turns off the switch by time of day if that is on.
                ToggleTile {
                    height: (linkTile.height - 10) / 2
                    iconName: "contrast"
                    label: "Dark Mode"
                    detail: (Material3.darkMode ? "On" : "Off")
                        + (Material3.themeMode === "auto" ? " \u00b7 Auto" : "")
                    on: Material3.darkMode
                    onToggled: Material3.toggleDark()
                }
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
                    height: 24

                    Heading {
                        id: soundHeading
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Sound"
                    }

                    // The output in use. Opens the list of the others.
                    Rectangle {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: outputRow.implicitWidth + 18
                        height: 24
                        radius: Material3.glassRadius(8)
                        color: Material3.glassFill(outputHover.hovered || card.outputsOpen ? 0.16 : 0.08)

                        Row {
                            id: outputRow
                            anchors.centerIn: parent
                            spacing: 6

                            Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: AudioService.iconFor(AudioService.defaultSink)
                                size: 12
                                color: Material3.glassInk
                            }
                            Caption {
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(implicitWidth, 190)
                                text: AudioService.label(AudioService.defaultSink)
                                color: Material3.glassInk
                            }
                            Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: "expand_more"
                                size: 12
                                color: Material3.glassDim
                                rotation: card.outputsOpen ? 180 : 0
                                Behavior on rotation {
                                    NumberAnimation { duration: Material3.durationMedium; easing.type: Easing.OutCubic }
                                }
                            }
                        }
                        HoverHandler { id: outputHover }
                        TapHandler { onTapped: card.outputsOpen = !card.outputsOpen }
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

                Item {
                    visible: height > 0
                    width: parent.width
                    height: card.outputsOpen && outputs.item ? outputs.item.implicitHeight : 0
                    clip: true
                    Behavior on height {
                        NumberAnimation { duration: Material3.durationMedium; easing.type: Easing.OutCubic }
                    }

                    Loader {
                        id: outputs
                        width: parent.width
                        active: card.outputsOpen || parent.height > 0
                        sourceComponent: OutputList { onDismiss: card.dismiss() }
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
