pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// CPU, memory and network throughput, shared by the bar readout, the shade's
// stat chips and the dock.
//
// A singleton rather than a component per consumer: the bar and the shade
// would otherwise each spawn their own `/proc` poll on their own timer, which
// is both wasteful and visibly inconsistent — two readouts sampling a second
// apart disagree about the same number.
Singleton {
    id: root

    // ── CPU ──────────────────────────────────────────────────────
    property int cpuPercent: 0
    readonly property string cpuLabel: root.cpuPercent + "%"

    // The last 30 samples (one minute), oldest first, for sparklines.
    property var cpuHistory: []

    property var _prevIdle: 0
    property var _prevTotal: 0

    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: cpuProc.running = true
    }

    Process {
        id: cpuProc
        command: ["sh", "-c", "head -n1 /proc/stat"]
        stdout: StdioCollector {
            onStreamFinished: {
                // /proc/stat's first line is cumulative jiffies since boot, so
                // instantaneous load is the delta between two samples — the
                // absolute values on their own mean nothing.
                const parts = text.trim().split(/\s+/).slice(1).map(Number)
                const idle = parts[3] + parts[4]
                const total = parts.reduce((a, b) => a + b, 0)

                const dIdle = idle - root._prevIdle
                const dTotal = total - root._prevTotal

                if (root._prevTotal > 0 && dTotal > 0) {
                    root.cpuPercent = Math.round(100 * (1 - dIdle / dTotal))
                    root.cpuHistory = root.cpuHistory.concat([root.cpuPercent]).slice(-30)
                }

                root._prevIdle = idle
                root._prevTotal = total
            }
        }
    }

    // ── Memory ───────────────────────────────────────────────────
    property real usedGiB: 0
    property real totalGiB: 0
    readonly property string memLabel:
        root.usedGiB.toFixed(1) + "/" + root.totalGiB.toFixed(0) + "G"
    readonly property real memFraction:
        root.totalGiB > 0 ? root.usedGiB / root.totalGiB : 0

    Timer {
        interval: 5000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: memProc.running = true
    }

    Process {
        id: memProc
        command: ["sh", "-c", "grep -E '^(MemTotal|MemAvailable):' /proc/meminfo"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n")
                let total = 0, avail = 0
                for (const line of lines) {
                    const [key, val] = line.split(":")
                    const kib = parseInt(val.trim().split(/\s+/)[0], 10)
                    if (key === "MemTotal") total = kib
                    // MemAvailable, not MemFree — free excludes reclaimable
                    // cache and badly overstates how much RAM is in use.
                    else if (key === "MemAvailable") avail = kib
                }
                root.totalGiB = total / 1048576
                root.usedGiB = (total - avail) / 1048576
            }
        }
    }

    // ── Network ──────────────────────────────────────────────────
    // Bytes per second down and up, summed over every interface but
    // loopback. Like the CPU, /proc/net/dev holds running totals, so the
    // rate is the delta between two samples over the time between them.
    property real rxRate: 0
    property real txRate: 0
    // Download rate over the last 30 seconds, oldest first, for sparklines.
    property var rxHistory: []
    readonly property string rxLabel: root.formatRate(root.rxRate)
    readonly property string txLabel: root.formatRate(root.txRate)

    property real _prevRx: -1
    property real _prevTx: -1
    property real _prevNetAt: 0

    function formatRate(bytesPerSec) {
        if (bytesPerSec >= 1048576) return (bytesPerSec / 1048576).toFixed(1) + " MB/s"
        if (bytesPerSec >= 1024) return Math.round(bytesPerSec / 1024) + " KB/s"
        return Math.round(bytesPerSec) + " B/s"
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: netProc.running = true
    }

    Process {
        id: netProc
        command: ["cat", "/proc/net/dev"]
        stdout: StdioCollector {
            onStreamFinished: {
                let rx = 0, tx = 0
                for (const line of text.split("\n").slice(2)) {
                    const [name, rest] = line.split(":")
                    if (!rest || name.trim() === "lo") continue
                    const f = rest.trim().split(/\s+/).map(Number)
                    rx += f[0]
                    tx += f[8]
                }
                const now = Date.now()
                if (root._prevRx >= 0 && now > root._prevNetAt) {
                    const dt = (now - root._prevNetAt) / 1000
                    root.rxRate = Math.max(0, (rx - root._prevRx) / dt)
                    root.rxHistory = root.rxHistory.concat([root.rxRate]).slice(-30)
                    root.txRate = Math.max(0, (tx - root._prevTx) / dt)
                }
                root._prevRx = rx
                root._prevTx = tx
                root._prevNetAt = now
            }
        }
    }
}
