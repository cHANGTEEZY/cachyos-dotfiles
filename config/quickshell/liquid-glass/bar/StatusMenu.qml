import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.UPower
import "../components"
import "../services"
import "../themes"

// The dropdown under one menu bar status icon, like the macOS status menus.
// `mode` picks which menu is built: wifi, bluetooth, sound, playing, focus
// or battery. Only the open menu exists, so the Wi-Fi and Bluetooth scans run
// only while their menu is showing.
Rectangle {
    id: menu

    property string mode: ""
    // The screen the menu is on, for the glass.
    property var screen: null
    // How far open the menu is, 0..1: the bar scales and fades it with this.
    property real show: 1
    signal dismiss()

    // The shell's settings window. Joining a secured Wi-Fi network happens
    // there too, because it needs a passphrase field.
    function openSettings() {
        Quickshell.execDetached(["qs", "--no-duplicate", "-p", Quickshell.shellPath("ControlCenter.qml")])
        menu.dismiss()
    }

    function useNetwork(net) {
        if (net.connected) net.disconnect()
        else if (ConnectivityService.needsPassphrase(net) || ConnectivityService.isEnterprise(net)) menu.openSettings()
        else net.connect()
    }

    width: 300
    height: loader.item ? loader.item.implicitHeight + 16 : 0
    radius: Material3.glassRadius(14)
    color: Material3.glassTint
    border.width: 1
    border.color: Material3.glassBorder

    Glass { screen: menu.screen; follow: menu.show }

    // Clicks on the menu stay on the menu; the window behind it closes it.
    MouseArea { anchors.fill: parent }

    // Inline components cannot see this file's ids, so they carry their own
    // colors and report taps through signals.

    // The on/off switch beside a menu title.
    component Toggle: Item {
        id: toggle
        property bool on: false
        signal toggled()

        width: 36
        height: 20

        Rectangle {
            anchors.fill: parent
            radius: 10
            color: toggle.on ? Material3.primary : Material3.glassFill(0.2)
            Behavior on color { ColorAnimation { duration: Material3.durationShort } }
        }
        Rectangle {
            x: toggle.on ? 18 : 2
            y: 2
            width: 16
            height: 16
            radius: 8
            color: toggle.on ? Material3.on.primary : "#fefefe"
            Behavior on x { NumberAnimation { duration: Material3.durationShort; easing.type: Easing.OutCubic } }
        }
        TapHandler { onTapped: toggle.toggled() }
    }

    // Menu title, with an optional switch or a value on the right.
    component Title: Item {
        id: title
        property string text: ""
        property string value: ""
        property bool switchShown: false
        property bool on: false
        signal toggled()

        width: parent ? parent.width : 0
        height: 34

        Text {
            anchors.left: parent.left
            anchors.leftMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: title.text
            color: Material3.glassInk
            font.family: Material3.fontFamily
            font.pixelSize: 13
            font.weight: Font.DemiBold
        }
        Text {
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            visible: title.value !== ""
            text: title.value
            color: Material3.glassDim
            font.family: Material3.fontFamily
            font.pixelSize: 13
        }
        Toggle {
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            visible: title.switchShown
            on: title.on
            onToggled: title.toggled()
        }
    }

    component Separator: Item {
        width: parent ? parent.width : 0
        height: 9

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            height: 1
            color: Material3.glassFill(0.12)
        }
    }

    // Small heading above a group of entries.
    component Section: Item {
        property alias text: sectionText.text
        width: parent ? parent.width : 0
        height: 22

        Text {
            id: sectionText
            anchors.left: parent.left
            anchors.leftMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            color: Material3.glassDim
            font.family: Material3.fontFamily
            font.pixelSize: 11
            font.weight: Font.DemiBold
        }
    }

    // A line of plain text, for empty lists and status.
    component Note: Item {
        property alias text: noteText.text
        width: parent ? parent.width : 0
        height: 28

        Text {
            id: noteText
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            color: Material3.glassDim
            font.family: Material3.fontFamily
            font.pixelSize: 12
            elide: Text.ElideRight
        }
    }

    // A network, device or output: a round icon that takes the accent when it is
    // the one in use, its name, and an optional detail and trailing icon.
    component Entry: Item {
        id: entry
        property string iconName: ""
        property string label: ""
        property string detail: ""
        property string trailingIcon: ""
        property bool lit: false
        signal tapped()

        width: parent ? parent.width : 0
        height: 36

        Rectangle {
            anchors.fill: parent
            radius: Material3.glassRadius(8)
            color: Material3.glassWash
            opacity: entryHover.hovered ? 0.1 : 0
        }
        Rectangle {
            id: entryDot
            anchors.left: parent.left
            anchors.leftMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            width: 26
            height: 26
            radius: 13
            color: entry.lit ? Material3.primary : Material3.glassFill(0.14)

            Icon {
                anchors.centerIn: parent
                name: entry.iconName
                size: 14
                fill: true
                color: entry.lit ? Material3.on.primary : Material3.glassInk
            }
        }
        Column {
            anchors.left: entryDot.right
            anchors.leftMargin: 9
            anchors.right: entryTrail.left
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter

            Text {
                width: parent.width
                text: entry.label
                color: Material3.glassInk
                font.family: Material3.fontFamily
                font.pixelSize: 13
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
            Text {
                width: parent.width
                visible: entry.detail !== ""
                text: entry.detail
                color: Material3.glassDim
                font.family: Material3.fontFamily
                font.pixelSize: 10
                elide: Text.ElideRight
            }
        }
        Icon {
            id: entryTrail
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            width: entry.trailingIcon !== "" ? 14 : 0
            visible: entry.trailingIcon !== ""
            name: entry.trailingIcon !== "" ? entry.trailingIcon : "circle"
            size: 12
            color: Material3.glassDim
        }
        HoverHandler { id: entryHover }
        TapHandler { onTapped: entry.tapped() }
    }

    // A command at the bottom of a menu, like "Wi-Fi Settings…".
    component Command: Item {
        id: action
        property string label: ""
        signal tapped()

        width: parent ? parent.width : 0
        height: 28

        Rectangle {
            anchors.fill: parent
            radius: Material3.glassRadius(8)
            color: Material3.glassWash
            opacity: actionHover.hovered ? 0.1 : 0
        }
        Text {
            anchors.left: parent.left
            anchors.leftMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: action.label
            color: Material3.glassInk
            font.family: Material3.fontFamily
            font.pixelSize: 13
        }
        HoverHandler { id: actionHover }
        TapHandler { onTapped: action.tapped() }
    }

    Loader {
        id: loader
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 8
        sourceComponent: menu.mode === "wifi" ? wifiMenu
            : menu.mode === "bluetooth" ? bluetoothMenu
            : menu.mode === "sound" ? soundMenu
            : menu.mode === "playing" ? playingMenu
            : menu.mode === "focus" ? focusMenu
            : menu.mode === "battery" ? batteryMenu
            : null
    }

    Component {
        id: wifiMenu

        Column {
            Component.onCompleted: ConnectivityService.holdWifiScan()
            Component.onDestruction: ConnectivityService.releaseWifiScan()

            Title {
                text: "Wi-Fi"
                switchShown: ConnectivityService.wifiAvailable
                on: Networking.wifiEnabled
                onToggled: Networking.wifiEnabled = !Networking.wifiEnabled
            }
            Separator {}

            Flickable {
                visible: Networking.wifiEnabled && ConnectivityService.wifiNetworks.length > 0
                width: parent.width
                // Seven networks show at once; a longer list scrolls.
                height: Math.min(contentHeight, 252)
                contentHeight: wifiList.implicitHeight
                boundsBehavior: Flickable.StopAtBounds
                clip: true

                Column {
                    id: wifiList
                    width: parent.width

                    Repeater {
                        model: Networking.wifiEnabled ? ConnectivityService.wifiNetworks : []

                        delegate: Entry {
                            required property var modelData
                            iconName: "wifi"
                            label: modelData.name
                            detail: modelData.connected ? "Connected"
                                : modelData.stateChanging ? "Connecting\u2026" : ""
                            trailingIcon: ConnectivityService.isOpen(modelData) ? "" : "lock"
                            lit: modelData.connected
                            onTapped: menu.useNetwork(modelData)
                        }
                    }
                }
            }
            Note {
                visible: !Networking.wifiEnabled || ConnectivityService.wifiNetworks.length === 0
                text: !ConnectivityService.wifiAvailable ? "No Wi-Fi adapter found"
                    : !Networking.wifiEnabled ? "Wi-Fi is off"
                    : ConnectivityService.wifiScanning ? "Looking for networks\u2026" : "No networks found"
            }

            Separator {}
            Command {
                label: "Wi-Fi Settings\u2026"
                onTapped: menu.openSettings()
            }
        }
    }

    Component {
        id: bluetoothMenu

        Column {
            Component.onCompleted: ConnectivityService.holdBtScan()
            Component.onDestruction: ConnectivityService.releaseBtScan()

            Title {
                text: "Bluetooth"
                switchShown: ConnectivityService.btAvailable
                on: ConnectivityService.btEnabled
                onToggled: Bluetooth.defaultAdapter.enabled = !Bluetooth.defaultAdapter.enabled
            }
            Separator {}

            Flickable {
                visible: ConnectivityService.btEnabled && ConnectivityService.btDevices.length > 0
                width: parent.width
                height: Math.min(contentHeight, 252)
                contentHeight: btList.implicitHeight
                boundsBehavior: Flickable.StopAtBounds
                clip: true

                Column {
                    id: btList
                    width: parent.width

                    Repeater {
                        model: ConnectivityService.btEnabled ? ConnectivityService.btDevices : []

                        delegate: Entry {
                            required property var modelData
                            iconName: modelData.connected ? "bluetooth_connected" : "bluetooth"
                            label: ConnectivityService.btLabel(modelData)
                            detail: ConnectivityService.btStatus(modelData)
                            lit: modelData.connected
                            onTapped: ConnectivityService.btPrimaryAction(modelData)
                        }
                    }
                }
            }
            Note {
                visible: !ConnectivityService.btEnabled || ConnectivityService.btDevices.length === 0
                text: !ConnectivityService.btAvailable ? "Bluetooth is not available"
                    : !ConnectivityService.btEnabled ? "Bluetooth is off"
                    : ConnectivityService.btScanning ? "Looking for devices\u2026" : "No devices found"
            }

            Separator {}
            Command {
                label: "Bluetooth Settings\u2026"
                onTapped: menu.openSettings()
            }
        }
    }

    Component {
        id: soundMenu

        Column {
            Title {
                text: "Sound"
                value: AudioService.muted ? "Muted" : Math.round(volumeSlider.value * 100) + "%"
            }
            Item {
                width: parent.width
                height: 34

                MacSlider {
                    id: volumeSlider
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    iconName: AudioService.muted ? "volume_off"
                        : AudioService.volume > 0.5 ? "volume_up" : "volume_down"
                    onMoved: (v) => AudioService.setDefaultVolume(v)
                    Binding {
                        target: volumeSlider
                        property: "value"
                        value: AudioService.volume
                        when: !volumeSlider.dragging
                    }
                }
            }
            Separator {}
            Section { text: "Output" }

            Repeater {
                model: AudioService.sinks

                delegate: Entry {
                    required property var modelData
                    iconName: AudioService.iconFor(modelData)
                    label: AudioService.label(modelData)
                    lit: modelData === AudioService.defaultSink
                    onTapped: AudioService.setDefaultSink(modelData)
                }
            }
            Note {
                visible: AudioService.sinks.length === 0
                text: "No output devices"
            }

            Separator {}
            Command {
                label: "Sound Settings\u2026"
                onTapped: menu.openSettings()
            }
        }
    }

    Component {
        id: playingMenu

        Column {
            Title { text: "Now Playing" }
            Item {
                width: parent.width
                height: 56

                NowPlayingRow {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                }
            }
        }
    }

    Component {
        id: focusMenu

        Column {
            Title { text: "Focus" }
            Entry {
                iconName: "dark_mode"
                label: "Do Not Disturb"
                detail: DndStore.active ? "On" : "Off"
                lit: DndStore.active
                onTapped: DndStore.toggle()
            }
            Separator {}
            Command {
                label: "Notification Settings\u2026"
                onTapped: menu.openSettings()
            }
        }
    }

    Component {
        id: batteryMenu

        Column {
            id: batteryCol
            readonly property var device: UPower.displayDevice
            readonly property bool charging: device && (device.state === UPowerDeviceState.Charging
                || device.state === UPowerDeviceState.PendingCharge)
            readonly property bool full: device && device.state === UPowerDeviceState.FullyCharged

            Title {
                text: "Battery"
                value: batteryCol.device ? Math.round(batteryCol.device.percentage * 100) + "%" : ""
            }
            Note {
                text: "Power Source: " + (batteryCol.charging || batteryCol.full ? "Power Adapter" : "Battery")
            }
            Separator {}
            Command {
                label: "Battery Settings\u2026"
                onTapped: menu.openSettings()
            }
        }
    }
}
