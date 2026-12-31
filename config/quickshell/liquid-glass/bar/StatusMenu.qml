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
            MenuParts.Separator {}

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

                        delegate: MenuParts.Entry {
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
            MenuParts.Note {
                visible: !Networking.wifiEnabled || ConnectivityService.wifiNetworks.length === 0
                text: !ConnectivityService.wifiAvailable ? "No Wi-Fi adapter found"
                    : !Networking.wifiEnabled ? "Wi-Fi is off"
                    : ConnectivityService.wifiScanning ? "Looking for networks\u2026" : "No networks found"
            }

            MenuParts.Separator {}
            MenuParts.Command {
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
            MenuParts.Separator {}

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

                        delegate: MenuParts.Entry {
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
            MenuParts.Note {
                visible: !ConnectivityService.btEnabled || ConnectivityService.btDevices.length === 0
                text: !ConnectivityService.btAvailable ? "Bluetooth is not available"
                    : !ConnectivityService.btEnabled ? "Bluetooth is off"
                    : ConnectivityService.btScanning ? "Looking for devices\u2026" : "No devices found"
            }

            MenuParts.Separator {}
            MenuParts.Command {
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
            MenuParts.Separator {}
            OutputList { onDismiss: menu.dismiss() }

            MenuParts.Separator {}
            MenuParts.Command {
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
            MenuParts.Entry {
                iconName: "dark_mode"
                label: "Do Not Disturb"
                detail: DndStore.active ? "On" : "Off"
                lit: DndStore.active
                onTapped: DndStore.toggle()
            }
            MenuParts.Separator {}
            MenuParts.Command {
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
            MenuParts.Note {
                text: "Power Source: " + (batteryCol.charging || batteryCol.full ? "Power Adapter" : "Battery")
            }
            MenuParts.Separator {}
            MenuParts.Command {
                label: "Battery Settings\u2026"
                onTapped: menu.openSettings()
            }
        }
    }
}
