pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../themes"

// Pointer position in Hyprland's global layout coordinates. The window edge
// light (effects/EdgeLight) lets all input through, so it never receives
// pointer events; it follows the cursor through this instead. Backed by
// scripts/cursor-stream.py, which only prints when the cursor moves, and
// runs only while a theme with chrome edges is active.
Singleton {
    id: root

    property real x: 0
    property real y: 0

    Process {
        running: Material3.chromeEdges
        command: ["python3", "-u", Quickshell.shellPath("scripts/cursor-stream.py")]
        stdout: SplitParser {
            onRead: line => {
                const parts = line.split(" ")
                if (parts.length !== 2) return
                root.x = Number(parts[0])
                root.y = Number(parts[1])
            }
        }
    }
}
