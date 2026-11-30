pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The wallpaper on each screen, as awww reports it. Re-read every 20 s (the
// Control Center can change it), and retried quickly at login while awww
// isn't answering yet.
Singleton {
    id: root

    // { "DP-1": "/path/to/image.jpg", ... }
    property var paths: ({})

    function pathFor(screenName) {
        if (root.paths[screenName]) return root.paths[screenName]
        for (const k in root.paths) return root.paths[k]   // any screen's, as a fallback
        return ""
    }

    Process {
        id: query
        running: true
        command: ["awww", "query"]
        stdout: StdioCollector {
            onStreamFinished: {
                const next = {}
                for (const l of text.split("\n")) {
                    const m = l.match(/^:?\s*([^:]+):.*image:\s*(.+)$/)
                    if (m) next[m[1].trim()] = m[2].trim()
                }
                if (JSON.stringify(next) !== JSON.stringify(root.paths)) root.paths = next
            }
        }
    }
    Timer {
        interval: Object.keys(root.paths).length ? 20000 : 500
        running: true
        repeat: true
        onTriggered: if (!query.running) query.running = true
    }
}
