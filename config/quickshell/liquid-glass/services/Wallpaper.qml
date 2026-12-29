pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../themes"

// The wallpaper on each screen, as awww reports it. Re-read every few seconds
// (the wallpaper picker can change it), soon after a theme change, and retried
// quickly at login while awww isn't answering yet.
Singleton {
    id: root

    // { "DP-1": "/path/to/image.jpg", ... }
    property var paths: ({})
    readonly property string current: root.pathFor("")

    function pathFor(screenName) {
        if (root.paths[screenName]) return root.paths[screenName]
        for (const k in root.paths) return root.paths[k]   // any screen's, as a fallback
        return ""
    }

    // The menu bar has no background, so its text has to suit the strip of
    // wallpaper behind it: dark on a bright sky, white on anything else.
    property bool brightTop: false
    readonly property color barInk: root.brightTop ? "#1c1c1e" : "#ffffff"
    onCurrentChanged: if (root.current !== "") {
        strip.running = false
        strip.command = ["magick", "-define", "jpeg:size=640x360", root.current + "[0]",
            "-resize", "256x144^", "-gravity", "center", "-extent", "256x144",
            "-gravity", "north", "-crop", "256x4+0+0", "+repage",
            "-colorspace", "gray", "-format", "%[fx:mean]", "info:"]
        strip.running = true
    }
    Process {
        id: strip
        stdout: StdioCollector {
            onStreamFinished: {
                const mean = parseFloat(text)
                if (!isNaN(mean)) root.brightTop = mean > 0.6
            }
        }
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
        interval: Object.keys(root.paths).length ? 5000 : 500
        running: true
        repeat: true
        onTriggered: if (!query.running) query.running = true
    }
    Timer {
        id: soon
        interval: 400
        onTriggered: query.running = true
    }
    Connections {
        target: Material3
        function onWallpaperApplied() { soon.restart() }
    }
}
