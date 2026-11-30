pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The shell's notifications, for processes that aren't the shell (Control
// Center). Polls the shell's "notifications" IPC target every 2 s while
// something is using it, and forwards dismiss/open/clear back to it.
Singleton {
    id: root

    property var items: []
    readonly property var _cmd: ["qs", "-p", Quickshell.shellPath("shell.qml"), "ipc", "call", "notifications"]

    Process {
        id: poll
        command: root._cmd.concat(["list"])
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.items = JSON.parse(text.trim() || "[]") } catch (e) {}
            }
        }
    }
    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!poll.running) poll.running = true
    }

    function dismiss(id) {
        root.items = root.items.filter(i => i.id !== id)
        Quickshell.execDetached(root._cmd.concat(["dismiss", String(id)]))
    }
    function activate(id) {
        root.items = root.items.filter(i => i.id !== id)
        Quickshell.execDetached(root._cmd.concat(["activate", String(id)]))
    }
    function clear() {
        root.items = []
        Quickshell.execDetached(root._cmd.concat(["clear"]))
    }
}
