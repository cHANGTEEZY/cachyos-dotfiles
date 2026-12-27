pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../themes"

Singleton {
    id: root

    property bool enabled: false
    property var state: null

    // Pass only the target. The worker suppresses pointer warps during the switch.
    function send(address = "") {
        if (!worker.running) {
            worker.running = true
            return
        }
        worker.write(JSON.stringify({
            enabled: root.enabled, reduced: Material3.reduceMotion, address: address
        }) + "\n")
    }

    function toggle() { root.enabled = !root.enabled }

    function showApp(key) {
        if (!enabled || !state || !key) return false
        const match = state.apps.find(a => a.key === key)
                   || state.apps.find(a => a.key.includes(key) || key.includes(a.key))
        if (!match) return false
        send(match.address)
        return true
    }

    onEnabledChanged: {
        refresh.stop()
        state = null
        send()
    }

    IpcHandler {
        target: "stagemanager"
        function toggle(): void { root.toggle() }
        function enable(): void { root.enabled = true }
        function disable(): void { root.enabled = false }
        function select(address: string): void {
            if (root.enabled && /^0x[0-9a-f]+$/i.test(address)) root.send(address)
        }
    }

    Process {
        id: worker
        command: ["python3", "-u", Quickshell.shellPath("scripts/stage_manager.py")]
        stdinEnabled: true
        onStarted: root.send()
        stdout: SplitParser {
            onRead: line => {
                const snapshot = JSON.parse(line)
                if (root.enabled && snapshot.enabled) root.state = snapshot
            }
        }
        onExited: {
            if (root.enabled) {
                console.warn("Stage Manager stopped. Recovering parked windows.")
                root.enabled = false
            }
        }
    }

    // One check at startup recovers windows from a previously interrupted session.
    Component.onCompleted: worker.running = true

    Timer {
        id: refresh
        interval: 45
        onTriggered: root.send()
    }
    Connections {
        target: Hyprland
        enabled: root.enabled
        function onRawEvent(event) {
            if (/^(openwindow|closewindow|movewindow|activewindow|workspace|focusedmon|fullscreen|activespecial|moveworkspace|pin|changefloatingmode)/.test(event.name))
                refresh.restart()
        }
    }
    Connections {
        target: Material3
        function onReduceMotionChanged() { if (root.enabled) refresh.restart() }
        function onChromeEdgesChanged() { if (!Material3.chromeEdges) root.enabled = false }
    }
}
