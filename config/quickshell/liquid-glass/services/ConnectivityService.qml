pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking

// Single source of truth for Wi-Fi and Bluetooth state, shared by the shade's
// inline DevicePicker and the Control Center's Network section.
//
// It exists mainly to own the two *scans*. Both scanning modes are stateful
// hardware switches (NetworkManager's periodic AP scan, BlueZ discovery) that
// drain power and must be turned back off; with the logic duplicated per-view
// they leak whenever one view closes while another is still open. Here a
// refcount tracks how many views want each scan, and the hardware follows.
Singleton {
    id: root

    // ── Wi-Fi ────────────────────────────────────────────────────
    // Networking exposes a flat device list; the Wi-Fi one is whichever
    // device carries a `networks` model.
    readonly property var wifiDevice: {
        const devices = Networking.devices ? Networking.devices.values : []
        for (let i = 0; i < devices.length; i++)
            if (devices[i].networks) return devices[i]
        return null
    }

    readonly property bool wifiEnabled: Networking.wifiEnabled
    readonly property bool wifiAvailable: root.wifiDevice !== null

    property int _wifiScanHolds: 0
    readonly property bool wifiScanning: root._wifiScanHolds > 0 && root.wifiEnabled

    // NetworkManager reports every BSSID it hears, so a mesh or a multi-band
    // router shows up several times under one SSID. Collapse by name, keeping
    // the strongest sighting — that's the one NM would actually associate to.
    readonly property var wifiNetworks: {
        const dev = root.wifiDevice
        if (!dev || !dev.networks) return []
        const seen = ({})
        const out = []
        const nets = dev.networks.values
        for (let i = 0; i < nets.length; i++) {
            const n = nets[i]
            if (!n.name) continue          // hidden SSID — nothing to show
            const prev = seen[n.name]
            if (prev === undefined) {
                seen[n.name] = out.length
                out.push(n)
            } else if (n.signalStrength > out[prev].signalStrength) {
                out[prev] = n
            }
        }
        // Connected first, then saved, then by signal — the order in which a
        // person is most likely to want them.
        return out.sort((a, b) => {
            if (a.connected !== b.connected) return a.connected ? -1 : 1
            if (a.known !== b.known) return a.known ? -1 : 1
            return b.signalStrength - a.signalStrength
        })
    }

    // WifiSecurityType: everything except Open (and Unknown) needs a secret.
    // Enterprise variants need a full 802.1x profile rather than a PSK, so
    // they're flagged separately and handed off to an external editor.
    function isOpen(net) {
        return net.security === WifiSecurityType.Open
    }
    function isEnterprise(net) {
        return net.security === WifiSecurityType.Wpa2Eap
            || net.security === WifiSecurityType.WpaEap
            || net.security === WifiSecurityType.DynamicWep
            || net.security === WifiSecurityType.Leap
            || net.security === WifiSecurityType.Wpa3SuiteB192
    }
    function securityLabel(net) {
        return WifiSecurityType.toString(net.security)
    }

    // 0..4 bars, for the segmented strength meter.
    function signalBars(net) {
        const s = net.signalStrength || 0
        if (s >= 0.8) return 4
        if (s >= 0.55) return 3
        if (s >= 0.3) return 2
        if (s > 0) return 1
        return 0
    }

    // A saved or open network can be joined directly; anything else needs the
    // caller to collect a passphrase first and use `joinWifiWithPsk`.
    function needsPassphrase(net) {
        return !net.known && !root.isOpen(net) && !root.isEnterprise(net)
    }
    function joinWifi(net) { net.connect() }
    function joinWifiWithPsk(net, psk) { net.connectWithPsk(psk) }
    function leaveWifi(net) { net.disconnect() }
    function forgetWifi(net) { net.forget() }

    function holdWifiScan() {
        root._wifiScanHolds++
    }
    function releaseWifiScan() {
        root._wifiScanHolds = Math.max(0, root._wifiScanHolds - 1)
    }

    // Drives the hardware from the refcount. A Binding rather than an
    // imperative set so the scanner also switches off by itself when the
    // radio is disabled or the device disappears.
    Binding {
        target: root.wifiDevice
        property: "scannerEnabled"
        value: root.wifiScanning
        when: root.wifiDevice !== null
        restoreMode: Binding.RestoreBindingOrValue
    }

    // ── Bluetooth ────────────────────────────────────────────────
    readonly property var btAdapter: Bluetooth.defaultAdapter
    readonly property bool btAvailable: root.btAdapter !== null
    readonly property bool btEnabled: root.btAdapter ? root.btAdapter.enabled : false

    property int _btScanHolds: 0
    readonly property bool btScanning: root._btScanHolds > 0 && root.btEnabled

    // Connected, then paired, then freshly-discovered devices. Unnamed
    // devices are dropped: BlueZ surfaces every advertising beacon in range,
    // and a list of bare MAC addresses is noise, not choice.
    readonly property var btDevices: {
        const devices = Bluetooth.devices ? Bluetooth.devices.values : []
        const out = devices.filter(d => (d.name || d.deviceName))
        return out.sort((a, b) => {
            if (a.connected !== b.connected) return a.connected ? -1 : 1
            if (a.paired !== b.paired) return a.paired ? -1 : 1
            return (a.name || a.deviceName).localeCompare(b.name || b.deviceName)
        })
    }

    function btLabel(dev) {
        return dev.name || dev.deviceName || dev.address
    }
    function btStatus(dev) {
        if (dev.pairing) return "Pairing…"
        if (dev.connected) return "Connected"
        if (dev.paired) return "Paired"
        return "Available"
    }

    // One tap does the obvious next thing for the device's current state:
    // unpaired devices pair (BlueZ auto-connects most profiles after a
    // successful pair), paired ones toggle their connection.
    function btPrimaryAction(dev) {
        if (dev.pairing) dev.cancelPair()
        else if (!dev.paired) dev.pair()
        else if (dev.connected) dev.disconnect()
        else dev.connect()
    }
    function btPrimaryVerb(dev) {
        if (dev.pairing) return "Cancel"
        if (!dev.paired) return "Pair"
        return dev.connected ? "Disconnect" : "Connect"
    }
    function forgetBt(dev) { dev.forget() }

    function holdBtScan() {
        root._btScanHolds++
    }
    function releaseBtScan() {
        root._btScanHolds = Math.max(0, root._btScanHolds - 1)
    }

    Binding {
        target: root.btAdapter
        property: "discovering"
        value: root.btScanning
        when: root.btAdapter !== null
        restoreMode: Binding.RestoreBindingOrValue
    }
}
