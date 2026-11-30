import QtQuick
import Quickshell
import Quickshell.Io

// Polls `rfkill` for whether all radios are soft-blocked (airplane mode).
Item {
    id: root
    property bool blocked: false

    function refresh() { proc.running = true }
    function setBlocked(value) {
        Quickshell.execDetached(["sh", "-c", value ? "rfkill block all" : "rfkill unblock all"])
        refreshDelay.start()
    }

    Timer {
        interval: 4000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    // Give rfkill a moment to apply before re-polling.
    Timer {
        id: refreshDelay
        interval: 350
        onTriggered: root.refresh()
    }

    Process {
        id: proc
        command: ["sh", "-c", "rfkill list | grep -q 'Soft blocked: yes' && echo blocked || echo unblocked"]
        stdout: StdioCollector {
            onStreamFinished: root.blocked = text.trim() === "blocked"
        }
    }
}
