import QtQuick
import Quickshell
import Quickshell.Io

// Brightness control that picks the correct backend per output:
//  - eDP-1 (laptop panel — has a real backlight device)  → brightnessctl
//  - external DDC/CI-capable monitors (no backlight)     → ddcutil over I2C
//
// `ddcutil detect` on this machine shows only the external Samsung display
// (card1-HDMI-A-1, I2C bus 3) supports DDC/CI; the laptop panel explicitly
// does not. Mixing these up is what made the slider control the wrong
// monitor — so we branch on `screen.name` instead of calling bare
// `brightnessctl set` (which always targets the default backlight device).
Item {
    id: root

    property var screen: null
    readonly property bool isLaptopPanel: screen && screen.name === "eDP-1"

    // 0..1, refreshed from whichever backend is active for `screen`
    property real current: 0.5

    function refresh() {
        getProc.command = root.isLaptopPanel
            ? ["sh", "-c", "brightnessctl -d intel_backlight g; brightnessctl -d intel_backlight m"]
            : ["sh", "-c", "ddcutil -b 3 getvcp 10 --brief"]
        getProc.running = true
    }

    function setBrightness(v) {
        const pct = Math.max(0, Math.min(100, Math.round(v * 100)))
        // Optimistic update — without this, the Binding in Shade.qml that
        // reasserts `value: brightnessProc.current` once dragging ends
        // would snap the slider back to the last polled (stale) reading.
        root.current = v
        setProc.command = root.isLaptopPanel
            ? ["sh", "-c", "brightnessctl -d intel_backlight set " + pct + "%"]
            : ["sh", "-c", "ddcutil -b 3 setvcp 10 " + pct]
        setProc.running = true
    }

    Process {
        id: getProc
        stdout: StdioCollector {
            onStreamFinished: {
                const t = text.trim()
                if (root.isLaptopPanel) {
                    // two lines: current value, max value
                    const lines = t.split("\n").map(s => Number(s.trim())).filter(n => !isNaN(n))
                    if (lines.length >= 2 && lines[1] > 0)
                        root.current = lines[0] / lines[1]
                } else {
                    // brief format: "VCP 10 <type> <current> <max>"
                    const parts = t.split(/\s+/)
                    const cur = Number(parts[3])
                    const max = Number(parts[4])
                    if (max > 0) root.current = cur / max
                }
            }
        }
    }

    Process { id: setProc }
}
