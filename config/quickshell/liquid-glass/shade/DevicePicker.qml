import QtQuick
import Quickshell
import Quickshell.Networking
import "../components"
import "../services"
import "../themes"

// Inline picker that slides open beneath the quick-settings grid when a
// Wi-Fi/Bluetooth tile is long-pressed. Lists everything the radios can
// currently see — in-range networks and discovered devices, not just the
// saved ones — and scans for the whole time it is open.
//
// What it deliberately does *not* do is collect a passphrase. The shade is a
// layer-shell surface with `WlrKeyboardFocus.None`, so a text field here
// would render but never receive a keystroke; joining a new secured network
// hands off to the Control Center, which is a focusable window.
Item {
    id: root

    property string mode: ""   // "" | "wifi" | "bluetooth" | "output"
    readonly property bool open: mode !== ""

    width: parent ? parent.width : 0
    implicitHeight: open ? Math.min(216, list.contentHeight + 16) : 0
    clip: true

    Behavior on implicitHeight {
        NumberAnimation { duration: Material3.durationMedium; easing.type: Easing.OutCubic }
    }

    // Scan only while actually open, and always release on close — the
    // service refcounts these so the Control Center can hold them too.
    property bool _holding: false
    onOpenChanged: root._syncScan()
    onModeChanged: root._syncScan()
    Component.onDestruction: root._release()

    function _syncScan() {
        root._release()
        if (!root.open) return
        // Only the two radio modes have a scan to hold; the output list is
        // pushed by PipeWire and needs no polling.
        if (root.mode === "wifi") ConnectivityService.holdWifiScan()
        else if (root.mode === "bluetooth") ConnectivityService.holdBtScan()
        else return
        root._holding = true
    }
    function _release() {
        if (!root._holding) return
        // Release whichever scan is actually held. `mode` may already have
        // changed by the time this runs, so both are unwound defensively —
        // the service floors at zero.
        ConnectivityService.releaseWifiScan()
        ConnectivityService.releaseBtScan()
        root._holding = false
    }

    readonly property var entries: {
        if (root.mode === "wifi") {
            return ConnectivityService.wifiNetworks.map(n => ({
                name: n.name,
                sub: n.connected ? "Connected"
                    : n.stateChanging ? "Connecting…"
                    : n.known ? "Saved"
                    : ConnectivityService.isOpen(n) ? "Open" : "Secured",
                bars: ConnectivityService.signalBars(n),
                icon: "",
                locked: !ConnectivityService.isOpen(n),
                connected: n.connected,
                action: function() {
                    if (n.connected) n.disconnect()
                    else if (ConnectivityService.needsPassphrase(n)
                             || ConnectivityService.isEnterprise(n)) {
                        // Needs typing — punt to the focusable window.
                        Quickshell.execDetached(
                            ["qs", "--no-duplicate", "-p", Quickshell.shellPath("ControlCenter.qml")])
                    } else n.connect()
                }
            }))
        }
        if (root.mode === "output") {
            return AudioService.sinks.map(n => ({
                name: AudioService.label(n),
                sub: n === AudioService.defaultSink
                    ? "Default · " + Math.round(AudioService.volumeOf(n) * 100) + "%"
                    : Math.round(AudioService.volumeOf(n) * 100) + "%",
                bars: -1,
                icon: AudioService.iconFor(n),
                locked: false,
                connected: n === AudioService.defaultSink,
                action: function() { AudioService.setDefaultSink(n) }
            }))
        }
        if (root.mode === "bluetooth") {
            return ConnectivityService.btDevices.map(d => ({
                name: ConnectivityService.btLabel(d),
                sub: ConnectivityService.btStatus(d),
                bars: -1,
                icon: d.connected ? "bluetooth_connected" : "bluetooth",
                locked: false,
                connected: d.connected,
                action: function() { ConnectivityService.btPrimaryAction(d) }
            }))
        }
        return []
    }

    Surface {
        anchors.fill: parent
        radius: Material3.shapeLG
        restColor: Material3.surfaceContainerHigh
        visible: root.open
        opacity: root.open ? 1 : 0

        Behavior on opacity { NumberAnimation { duration: Material3.durationShort } }

        ListView {
            id: list
            anchors.fill: parent
            anchors.margins: 6
            clip: true
            spacing: 2
            model: root.entries
            interactive: contentHeight > height

            delegate: Item {
                id: row
                required property var modelData
                width: list.width
                height: 44

                Surface {
                    id: rowSurface
                    anchors.fill: parent
                    radius: Material3.shapeSM
                    tonal: row.modelData.connected
                    restColor: "transparent"
                    tonalColor: Material3.withAlpha(Material3.primary, 0.12)

                    StateLayer {
                        color: row.modelData.connected ? Material3.primary : Material3.on.surfaceVariant
                        radius: rowSurface.radius
                        onTapped: row.modelData.action()
                    }

                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 12
                        spacing: 12

                        SignalMeter {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: row.modelData.bars >= 0
                            bars: row.modelData.bars
                            activeColor: row.modelData.connected
                                ? Material3.primary : Material3.on.surfaceVariant
                        }

                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: row.modelData.icon !== ""
                            name: row.modelData.icon
                            size: 18
                            color: row.modelData.connected
                                ? Material3.primary : Material3.on.surfaceVariant
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Row {
                                spacing: 5
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: row.modelData.name
                                    color: row.modelData.connected
                                        ? Material3.primary : Material3.on.surface
                                    font.family: Material3.fontFamily
                                    font.pixelSize: Material3.bodySize
                                }
                                Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: row.modelData.locked
                                    name: "lock"
                                    size: 11
                                    color: Material3.on.surfaceVariant
                                }
                            }
                            Text {
                                visible: row.modelData.sub !== ""
                                text: row.modelData.sub
                                color: Material3.on.surfaceVariant
                                font.family: Material3.fontFamilyMono
                                font.pixelSize: Material3.labelSize
                            }
                        }
                    }
                }
            }
        }

        // Scanning takes a moment to return anything, so an empty list says
        // "looking" rather than the flatly wrong "nothing here".
        Text {
            anchors.centerIn: parent
            visible: root.open && list.count === 0
            text: {
                if (root.mode === "wifi")
                    return ConnectivityService.wifiScanning ? "Scanning…" : "No networks found"
                if (root.mode === "output") return "No output devices"
                return ConnectivityService.btScanning ? "Scanning…" : "No devices found"
            }
            color: Material3.on.surfaceVariant
            font.family: Material3.fontFamilyMono
            font.pixelSize: Material3.labelSize
        }
    }
}
