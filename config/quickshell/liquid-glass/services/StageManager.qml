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
    property var savedHomes: ({})

    property bool switcherOpen: false
    property var switcherWindows: []
    property int switcherIndex: 0
    property string switcherOrigin: ""

    readonly property string stageFlagPath: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/liquid-glass-stage"
    readonly property var switcherWindow: switcherWindows[switcherIndex] || null

    FileView {
        id: storeFile
        path: Quickshell.shellPath("stagemanager.json")
        printErrors: false
        watchChanges: true
        preload: true
        onLoaded: root._loadHomes(text())
        onFileChanged: reload()
    }

    FileView {
        id: stageFlag
        path: root.stageFlagPath
        printErrors: false
    }

    function _loadHomes(raw) {
        try {
            const parsed = JSON.parse(raw)
            root.savedHomes = parsed && parsed.homes ? parsed.homes : ({})
        } catch (e) {
            root.savedHomes = ({})
        }
    }

    function writeStageFlag() {
        stageFlag.setText(root.enabled ? "1\n" : "0\n")
    }

    function normAddr(value) {
        const raw = String(value || "")
        if (!raw) return ""
        return /^0x/i.test(raw) ? raw.toLowerCase() : ("0x" + raw.toLowerCase())
    }

    function appKey(cls) {
        return String(cls || "").toLowerCase().replace(/[^a-z0-9]/g, "")
    }

    function currentWorkspace() {
        const mon = Hyprland.focusedMonitor
        return mon && mon.activeWorkspace ? mon.activeWorkspace.name : ""
    }

    function currentAddress() {
        const top = Hyprland.activeToplevel
        if (!top) return ""
        return root.normAddr((top.lastIpcObject && top.lastIpcObject.address) || top.address)
    }

    function homesNow() {
        const homes = (root.state && root.state.homes) ? root.state.homes : (root.savedHomes || ({}))
        const out = ({})
        for (const key in homes)
            out[root.normAddr(key)] = homes[key]
        return out
    }

    function collectWindows() {
        const workspace = root.currentWorkspace()
        if (!/^[1-9][0-9]*$/.test(workspace)) return []
        const homes = root.homesNow()
        const tops = Hyprland.toplevels ? Hyprland.toplevels.values : []
        const windows = []
        for (let i = 0; i < tops.length; i++) {
            const top = tops[i]
            const ipc = top.lastIpcObject || ({})
            if (ipc.mapped === false || ipc.hidden) continue
            const cls = ipc.class || ipc.initialClass || (top.wayland && top.wayland.appId) || ""
            if (!root.appKey(cls) || cls === "org.changteezy.screensaver") continue
            const here = (top.workspace && top.workspace.name) || (ipc.workspace && ipc.workspace.name) || ""
            const address = root.normAddr(ipc.address || top.address)
            if (!/^0x[0-9a-f]+$/.test(address)) continue
            let home = here
            if (here === "special:stagemanager")
                home = homes[address] || ""
            if (home !== workspace) continue
            if (here !== workspace && here !== "special:stagemanager") continue
            const history = ipc.focusHistoryID
            windows.push({
                address: address,
                app: cls,
                title: top.title || ipc.title || cls,
                history: history >= 0 ? history : 99999,
                parked: here === "special:stagemanager"
            })
        }
        windows.sort((a, b) => a.history - b.history)
        if (windows.length) return windows
        const fallback = (root.state && root.state.windows) ? root.state.windows : []
        return fallback.map(w => ({
            address: root.normAddr(w.address),
            app: w.app || "",
            title: w.title || w.app || "",
            history: w.history || 99999,
            parked: !!w.parked
        })).filter(w => /^0x[0-9a-f]+$/.test(w.address))
    }

    function cycleNative(reverse) {
        Hyprland.dispatch(reverse
            ? "hl.dsp.window.cycle_next({ next = false })"
            : "hl.dsp.window.cycle_next()")
    }

    function openSwitcher(reverse) {
        if (!root.enabled) {
            root.cycleNative(reverse)
            return
        }
        Hyprland.refreshToplevels()
        const windows = root.collectWindows()
        if (windows.length < 2) return
        if (!root.switcherOpen) {
            const current = root.currentAddress()
            const ordered = windows.slice()
            const idx = ordered.findIndex(w => w.address === current)
            if (idx > 0) {
                const head = ordered.splice(idx, 1)[0]
                ordered.unshift(head)
            }
            root.switcherWindows = ordered
            root.switcherOrigin = current
            root.switcherIndex = 0
            root.switcherOpen = true
        } else {
            const selected = root.switcherWindow ? root.switcherWindow.address : ""
            const live = windows.map(w => w.address)
            const kept = root.switcherWindows.filter(w => live.indexOf(w.address) >= 0)
            for (let i = 0; i < windows.length; i++)
                if (!kept.some(w => w.address === windows[i].address)) kept.push(windows[i])
            root.switcherWindows = kept
            let index = kept.findIndex(w => w.address === selected)
            root.switcherIndex = index < 0 ? 0 : index
        }
        root.stepSwitcher(reverse ? -1 : 1)
    }

    function stepSwitcher(delta) {
        const count = root.switcherWindows.length
        if (!count) return
        root.switcherIndex = (root.switcherIndex + delta + count) % count
    }

    function chooseSwitcher(index) {
        if (!root.switcherOpen) return
        if (index < 0 || index >= root.switcherWindows.length) return
        root.switcherIndex = index
        root.commitSwitcher()
    }

    function commitSwitcher() {
        if (!root.switcherOpen) return
        const target = root.switcherWindow
        const origin = root.switcherOrigin
        root.switcherOpen = false
        if (target && target.address && target.address !== origin)
            root.send(target.address)
    }

    function cancelSwitcher() {
        if (!root.switcherOpen) return
        root.switcherOpen = false
    }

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
        if (!root.enabled) root.switcherOpen = false
        root.writeStageFlag()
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
        function alttab(): void { root.openSwitcher(false) }
        function alttabprev(): void { root.openSwitcher(true) }
        function alttabcommit(): void { root.commitSwitcher() }
        function alttabcancel(): void { root.cancelSwitcher() }
        function alttabchoose(index: int): void { root.chooseSwitcher(index) }
    }

    Process {
        id: worker
        command: ["python3", "-u", Quickshell.shellPath("scripts/stage_manager.py")]
        stdinEnabled: true
        onStarted: root.send()
        stdout: SplitParser {
            onRead: line => {
                try {
                    const snapshot = JSON.parse(line)
                    if (root.enabled && snapshot.enabled) {
                        root.state = snapshot
                        if (snapshot.homes) root.savedHomes = snapshot.homes
                    }
                } catch (e) {
                    console.warn("Stage Manager snapshot was not JSON")
                }
            }
        }
        onExited: {
            if (root.enabled) {
                console.warn("Stage Manager stopped. Recovering parked windows.")
                root.enabled = false
            }
        }
    }

    Component.onCompleted: {
        root.writeStageFlag()
        worker.running = true
    }

    Timer {
        id: refresh
        interval: 18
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
