import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking
import "../../components"
import "../../services"
import "../../themes"
import "../components"

// Wi-Fi and Bluetooth. Unlike the shade's inline picker, this pane can take
// keyboard focus, so it owns the flows that need typing or confirmation:
// joining a secured network with a passphrase, pairing a new device, and
// forgetting either.
//
// Scans run only while this pane is on screen — see the ConnectivityService
// holds below, which switch the radios' scan modes off again on the way out.
Flickable {
    id: root
    contentWidth: width
    contentHeight: col.implicitHeight + 48
    clip: true

    // The SSID currently showing a passphrase prompt (only one at a time).
    property string pendingSsid: ""
    // Set when a join attempt comes back rejected, so the row can say why.
    property string failedSsid: ""
    property string failureReason: ""

    // Scanning is a hardware mode, not a one-shot: hold it while visible and
    // release on the way out, so a backgrounded Control Center isn't sitting
    // there keeping the radios awake.
    Component.onCompleted: {
        ConnectivityService.holdWifiScan()
        ConnectivityService.holdBtScan()
    }
    Component.onDestruction: {
        ConnectivityService.releaseWifiScan()
        ConnectivityService.releaseBtScan()
    }

    Column {
        id: col
        x: 24; y: 24
        width: root.width - 48
        spacing: 20

        SectionHeader {
            width: parent.width
            eyebrow: "Connectivity"
            title: "Network"
            description: "Wi-Fi networks and Bluetooth devices."
        }

        // ── Wi-Fi ────────────────────────────────────────────────
        SettingsSection {
            title: "Wi-Fi"

            SettingsRow {
                label: "Wi-Fi"
                description: !Networking.wifiHardwareEnabled ? "Blocked by hardware switch"
                    : Networking.wifiEnabled ? "Enabled" : "Disabled"
                MSwitch {
                    checked: Networking.wifiEnabled
                    enabled: Networking.wifiHardwareEnabled
                    onToggled: (c) => Networking.wifiEnabled = c
                }
            }

            SettingsRow {
                label: "Nearby networks"
                description: !ConnectivityService.wifiAvailable ? "No Wi-Fi adapter"
                    : ConnectivityService.wifiScanning ? "Scanning…"
                    : ConnectivityService.wifiNetworks.length + " found"

                Icon {
                    name: "progress_activity"
                    size: 18
                    color: Material3.primary
                    visible: ConnectivityService.wifiScanning

                    // A scan has no progress to report, so the spinner just
                    // signals "still looking" until results settle.
                    RotationAnimation on rotation {
                        running: ConnectivityService.wifiScanning
                        loops: Animation.Infinite
                        from: 0; to: 360
                        duration: 1200
                    }
                }
            }

            // Bounded and self-scrolling: a scan in a dense area returns
            // dozens of SSIDs, and an unbounded run of them pushes the whole
            // Bluetooth section off the bottom of the pane.
            ScrollList {
                width: parent.width
                maxHeight: 300

                Repeater {
                    model: Networking.wifiEnabled ? ConnectivityService.wifiNetworks : []

                    delegate: Column {
                        id: netRow
                        required property var modelData
                        width: parent.width
                        spacing: 0

                        readonly property bool isPending: root.pendingSsid === modelData.name
                        readonly property bool didFail: root.failedSsid === modelData.name

                        ConnectionRow {
                            width: parent.width
                            title: netRow.modelData.name
                            subtitle: {
                                if (netRow.didFail) return root.failureReason
                                if (netRow.modelData.stateChanging) return "Connecting…"
                                if (netRow.modelData.connected) return "Connected"
                                const sec = ConnectivityService.isOpen(netRow.modelData)
                                    ? "Open" : ConnectivityService.securityLabel(netRow.modelData)
                                return netRow.modelData.known ? "Saved · " + sec : sec
                            }
                            subtitleIsError: netRow.didFail
                            active: netRow.modelData.connected
                            busy: netRow.modelData.stateChanging

                            showLock: !ConnectivityService.isOpen(netRow.modelData)
                            bars: ConnectivityService.signalBars(netRow.modelData)

                            actionLabel: netRow.modelData.connected ? "Disconnect"
                                : netRow.isPending ? "Cancel" : "Connect"
                            secondaryLabel: netRow.modelData.known ? "Forget" : ""

                            onPrimary: {
                                root.failedSsid = ""
                                if (netRow.modelData.connected) {
                                    ConnectivityService.leaveWifi(netRow.modelData)
                                } else if (netRow.isPending) {
                                    root.pendingSsid = ""
                                } else if (ConnectivityService.isEnterprise(netRow.modelData)) {
                                    // 802.1x needs certificates, identities and
                                    // phase-2 settings — far past what a one-line
                                    // prompt can collect, so hand it to the full
                                    // NetworkManager editor instead of pretending.
                                    Quickshell.execDetached(["nm-connection-editor"])
                                } else if (ConnectivityService.needsPassphrase(netRow.modelData)) {
                                    root.pendingSsid = netRow.modelData.name
                                } else {
                                    ConnectivityService.joinWifi(netRow.modelData)
                                }
                            }
                            onSecondary: {
                                root.pendingSsid = ""
                                ConnectivityService.forgetWifi(netRow.modelData)
                            }
                        }

                        // Report why a join failed rather than silently reverting
                        // the row to "Available" — a wrong passphrase is by far
                        // the most common case and is otherwise invisible.
                        Connections {
                            target: netRow.modelData
                            function onConnectionFailed(reason) {
                                root.failedSsid = netRow.modelData.name
                                root.failureReason = reason === ConnectionFailReason.NoSecrets
                                    ? "Wrong passphrase"
                                    : ConnectionFailReason.toString(reason)
                                root.pendingSsid = ""
                            }
                        }

                        // Inline passphrase prompt, revealed under its own row.
                        Item {
                            width: parent.width
                            clip: true
                            implicitHeight: netRow.isPending ? 52 : 0

                            Behavior on implicitHeight {
                                NumberAnimation {
                                    duration: Material3.durationShort
                                    easing.type: Easing.OutCubic
                                }
                            }

                            Row {
                                anchors.left: parent.left
                                anchors.leftMargin: 42
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 8

                                MTextField {
                                    id: pskField
                                    width: parent.width - joinBtn.width - 8
                                    placeholder: "Passphrase"
                                    masked: true
                                    onAccepted: joinBtn.clicked()

                                    // Focus follows the prompt opening, so the
                                    // passphrase can be typed without a click.
                                    Connections {
                                        target: netRow
                                        function onIsPendingChanged() {
                                            if (netRow.isPending) pskField.forceFocus()
                                            else pskField.clear()
                                        }
                                    }
                                }

                                MButton {
                                    id: joinBtn
                                    text: "Join"
                                    variant: "filled"
                                    enabled: pskField.text.length >= 8
                                    onClicked: {
                                        ConnectivityService.joinWifiWithPsk(
                                            netRow.modelData, pskField.text)
                                        root.pendingSsid = ""
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Text {
                visible: Networking.wifiEnabled && ConnectivityService.wifiNetworks.length === 0
                text: ConnectivityService.wifiScanning ? "Scanning…" : "No networks found"
                color: Material3.on.surfaceVariant
                font.family: Material3.fontFamilyMono
                font.pixelSize: Material3.labelSize
            }
            Text {
                visible: !Networking.wifiEnabled
                text: "Wi-Fi is off"
                color: Material3.on.surfaceVariant
                font.family: Material3.fontFamilyMono
                font.pixelSize: Material3.labelSize
            }
        }

        // ── Bluetooth ────────────────────────────────────────────
        SettingsSection {
            title: "Bluetooth"

            SettingsRow {
                label: "Bluetooth"
                description: !ConnectivityService.btAvailable ? "No adapter"
                    : ConnectivityService.btEnabled ? "Enabled" : "Disabled"
                MSwitch {
                    checked: ConnectivityService.btEnabled
                    enabled: ConnectivityService.btAvailable
                    onToggled: (c) => {
                        if (ConnectivityService.btAdapter)
                            ConnectivityService.btAdapter.enabled = c
                    }
                }
            }

            SettingsRow {
                label: "Discoverable"
                description: "Let nearby devices find this machine"
                MSwitch {
                    checked: ConnectivityService.btAdapter
                        ? ConnectivityService.btAdapter.discoverable : false
                    enabled: ConnectivityService.btEnabled
                    onToggled: (c) => {
                        if (ConnectivityService.btAdapter)
                            ConnectivityService.btAdapter.discoverable = c
                    }
                }
            }

            SettingsRow {
                label: "Nearby devices"
                description: ConnectivityService.btScanning
                    ? "Scanning…" : ConnectivityService.btDevices.length + " known"

                Icon {
                    name: "bluetooth_searching"
                    size: 18
                    color: Material3.primary
                    visible: ConnectivityService.btScanning

                    SequentialAnimation on opacity {
                        running: ConnectivityService.btScanning
                        loops: Animation.Infinite
                        NumberAnimation { from: 1.0; to: 0.3; duration: 700 }
                        NumberAnimation { from: 0.3; to: 1.0; duration: 700 }
                    }
                }
            }

            Repeater {
                model: ConnectivityService.btEnabled ? ConnectivityService.btDevices : []

                delegate: ConnectionRow {
                    id: btRow
                    required property var modelData
                    width: parent.width

                    title: ConnectivityService.btLabel(modelData)
                    subtitle: {
                        const s = ConnectivityService.btStatus(modelData)
                        return modelData.batteryAvailable
                            ? s + " · " + Math.round(modelData.battery * 100) + "%"
                            : s
                    }
                    active: modelData.connected
                    busy: modelData.pairing
                    iconName: modelData.connected ? "bluetooth_connected" : "bluetooth"

                    actionLabel: ConnectivityService.btPrimaryVerb(modelData)
                    secondaryLabel: modelData.paired ? "Forget" : ""

                    onPrimary: ConnectivityService.btPrimaryAction(modelData)
                    onSecondary: ConnectivityService.forgetBt(modelData)
                }
            }

            Text {
                visible: ConnectivityService.btEnabled
                         && ConnectivityService.btDevices.length === 0
                text: ConnectivityService.btScanning ? "Scanning…" : "No devices found"
                color: Material3.on.surfaceVariant
                font.family: Material3.fontFamilyMono
                font.pixelSize: Material3.labelSize
            }
            Text {
                visible: !ConnectivityService.btEnabled
                text: "Bluetooth is off"
                color: Material3.on.surfaceVariant
                font.family: Material3.fontFamilyMono
                font.pixelSize: Material3.labelSize
            }
        }
    }
}
