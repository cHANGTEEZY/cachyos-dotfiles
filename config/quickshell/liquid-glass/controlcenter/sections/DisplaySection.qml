import QtQuick
import Quickshell
import Quickshell.Io
import "../../components"
import "../../services"
import "../../themes"
import "../components"

Flickable {
    id: root
    contentWidth: width
    contentHeight: col.implicitHeight + 48
    clip: true
    interactive: !root.confirmOpen

    property var monitors: []          // [{ name, width, height, refreshRate, scale, modes: [...] }]
    property int monitorIndex: 0
    readonly property var monitor: root.monitors.length > root.monitorIndex ? root.monitors[root.monitorIndex] : null
    readonly property var monitorNames: root.monitors.map(m => m.name)

    property int resolutionIndex: 0
    property real scaleValue: 1.0
    // Index into the four rotations below, and into Hyprland's transform enum.
    property int orientationIndex: 0
    // Labelled by rotation angle: the flipped-portrait/-landscape wording
    // renders as two identical-looking entries in the mono UI font.
    readonly property var orientationNames: ["0°", "90°", "180°", "270°"]
    property bool vrr: false

    property bool dirty: false
    // Live queries reflect the preview. Keep the first pre-edit rule per output.
    property var restoreRules: ({})
    property string reverting: ""
    property string _queuedRevertName: ""
    property string _queuedRevertRule: ""

    readonly property int confirmDurationSeconds: 15
    property bool confirmOpen: false
    property int secondsLeft: confirmDurationSeconds
    property string confirmMonitorName: ""
    property string confirmPreviousAngle: ""
    property string confirmNextAngle: ""

    Timer {
        id: confirmTimer
        interval: 1000
        repeat: true
        onTriggered: {
            if (root.secondsLeft > 1) {
                root.secondsLeft -= 1
            } else {
                stop()
                root.secondsLeft = 0
                root.revertMonitor()
            }
        }
    }

    function _setRestoreRule(name, rule) {
        const next = Object.assign({}, root.restoreRules)
        next[name] = rule
        root.restoreRules = next
    }

    function _removeRestoreRule(name) {
        const next = Object.assign({}, root.restoreRules)
        delete next[name]
        root.restoreRules = next
    }

    function revertAllPendingDetached() {
        confirmTimer.stop()
        root.confirmOpen = false
        if (applyProc.running) return
        const names = Object.keys(root.restoreRules)
        if (names.length === 0) return
        for (const name of names) {
            const rule = root.restoreRules[name]
            if (rule) Quickshell.execDetached(["hyprctl", "eval", rule])
        }
        root.restoreRules = ({})
        root.syncFromMonitor()
    }

    Component.onDestruction: revertAllPendingDetached()

    // Pull live monitor info — including each monitor's `availableModes` —
    // straight from `hyprctl monitors -j`, mirroring the live-`hyprctl`
    // pattern already used in WorkspacesSection/InputSection.
    Process {
        id: monitorsProc
        command: ["hyprctl", "monitors", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    if (root.confirmOpen || root.reverting) return
                    const data = JSON.parse(text)
                    root.monitors = data.map(m => ({
                        name: m.name,
                        width: m.width,
                        height: m.height,
                        refreshRate: m.refreshRate,
                        scale: m.scale,
                        // De-duplicate modes (Hyprland often lists the same
                        // resolution/refresh combo more than once).
                        modes: [...new Set(m.availableModes)],
                        transform: m.transform,
                        x: m.x,
                        y: m.y,
                    }))
                    if (root.monitor) root.syncFromMonitor()
                } catch (e) {}
            }
        }
    }
    Timer {
        id: settledRefresh
        interval: 350
        onTriggered: root.refreshMonitors()
    }
    function refreshMonitors() {
        if (root.confirmOpen) return
        if (monitorsProc.running || evalProc.running || applyProc.running)
            settledRefresh.restart()
        else
            monitorsProc.running = true
    }

    function syncFromMonitor() {
        const m = root.monitor
        if (!m) return
        const current = m.width + "x" + m.height + "@" + m.refreshRate.toFixed(2) + "Hz"
        let idx = m.modes.indexOf(current)
        if (idx < 0) {
            // Refresh-rate rounding can mismatch — fall back to matching
            // just the resolution prefix.
            idx = m.modes.findIndex(mode => mode.startsWith(m.width + "x" + m.height + "@"))
        }
        root.resolutionIndex = Math.max(0, idx)
        root.scaleValue = m.scale
        // Hyprland's transform enum: 0/1/2/3 are the unflipped rotations in
        // 90° steps; 4-7 are the flipped variants, which this control doesn't
        // offer, so anything above 3 falls back to "Landscape".
        root.orientationIndex = m.transform >= 0 && m.transform <= 3 ? m.transform : 0
        root.dirty = !!root.restoreRules[m.name]
    }

    // This Hyprland config is written in Lua, and the Lua parser rejects
    // `hyprctl keyword` outright ("keyword can't work with non-legacy
    // parsers. Use eval.") — so every live tweak below goes through
    // `hyprctl eval` running the same `hl.*` calls the config files use.
    Process {
        id: evalProc
        // Reread once the change has actually landed — rotating or moving one
        // monitor shifts the others, and a Qt.callLater would race the process.
        onExited: (code) => {
            if (root.reverting && code === 0)
                root._removeRestoreRule(root.reverting)
            root.reverting = ""
            if (root._queuedRevertRule !== "") {
                const name = root._queuedRevertName
                const rule = root._queuedRevertRule
                root._queuedRevertName = ""
                root._queuedRevertRule = ""
                root.reverting = name
                root.hyprEval(rule)
                return
            }
            // A preview must never replace the baseline. Hyprland can still
            // report the old transform immediately after eval returns.
            if (!root.confirmOpen) {
                root.syncFromMonitor()
                settledRefresh.restart()
            }
        }
    }
    function hyprEval(lua) {
        evalProc.command = ["hyprctl", "eval", lua]
        evalProc.running = true
    }

    // Build the `hl.monitor{...}` call for one monitor. `overrides` swaps in
    // pending edits (mode/scale/transform/position) for the live values.
    function monitorLua(m, overrides) {
        const o = overrides || {}
        const mode = o.mode !== undefined ? o.mode
            : (m.modes.length > 0 ? m.modes[0] : "preferred")
        const position = o.position !== undefined ? o.position : (m.x + "x" + m.y)
        const scale = o.scale !== undefined ? o.scale : m.scale.toFixed(2)
        const transform = o.transform !== undefined ? o.transform : m.transform
        return `hl.monitor({ output = "${m.name}", mode = "${mode}", `
             + `position = "${position}", scale = "${scale}", transform = ${transform} })`
    }

    // The mode string this monitor is currently running, as it appears in
    // `availableModes` — used when restating a monitor line we aren't editing.
    function currentMode(m) {
        const idx = m.modes.findIndex(mode => mode.startsWith(m.width + "x" + m.height + "@"))
        return idx >= 0 ? m.modes[idx] : "preferred"
    }

    // VRR is a global Hyprland toggle (0 = off, 1 = on, 2 = fullscreen-only)
    // — read it on open and push edits straight back.
    Process {
        id: vrrReadProc
        command: ["hyprctl", "getoption", "-j", "misc:vrr"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.vrr = JSON.parse(text).int !== 0 } catch (e) {}
            }
        }
    }
    function setVrr(enabled) {
        root.hyprEval(`hl.config({ misc = { vrr = ${enabled ? 1 : 0} } })`)
    }

    // Rotation applies live — Hyprland has no transform-only setter, so the
    // whole monitor description has to be restated.
    function setTransform(index) {
        const m = root.monitor
        if (!m) return
        const currentTransform = m.transform >= 0 && m.transform <= 3 ? m.transform : 0
        if (index === currentTransform && !root.restoreRules[m.name]) return
        if (!root.restoreRules[m.name]) {
            const exact = m.width + "x" + m.height + "@" + m.refreshRate.toFixed(2) + "Hz"
            root._setRestoreRule(m.name, root.monitorLua(m, {
                mode: m.modes.includes(exact) ? exact : root.currentMode(m),
                scale: String(m.scale)
            }))
            root.confirmPreviousAngle = root.orientationNames[currentTransform]
        }
        root.confirmMonitorName = m.name
        root.confirmNextAngle = root.orientationNames[index]
        root.dirty = true
        const mode = m.modes.length > root.resolutionIndex
            ? m.modes[root.resolutionIndex] : "preferred"
        root.hyprEval(root.monitorLua(m, {
            mode: mode,
            scale: root.scaleValue.toFixed(2),
            transform: index,
        }))
        root.secondsLeft = root.confirmDurationSeconds
        root.confirmOpen = true
        confirmTimer.restart()
    }

    function keepAndApply() {
        confirmTimer.stop()
        root.confirmOpen = false
        root.applyAll()
    }

    function revertMonitor() {
        confirmTimer.stop()
        const name = (root.confirmOpen && root.confirmMonitorName)
            ? root.confirmMonitorName
            : (root.monitor ? root.monitor.name : "")
        root.confirmOpen = false
        root.syncFromMonitor()
        const rule = root.restoreRules[name]
        if (!rule) {
            root.syncFromMonitor()
            return
        }
        if (evalProc.running) {
            root._queuedRevertName = name
            root._queuedRevertRule = rule
            return
        }
        root.reverting = name
        root.hyprEval(rule)
    }

    // "Apply" — hand every monitor's full description to the helper script,
    // which pushes it live via `hyprctl eval` and rewrites the matching
    // `hl.monitor` block in hypr/modules/monitors.lua so it survives a reload.
    Process {
        id: applyProc
        onExited: (code) => {
            if (code === 0) root.restoreRules = ({})
            root.refreshMonitors()
        }
    }
    function applyAll() {
        confirmTimer.stop()
        root.confirmOpen = false
        if (root.monitors.length === 0) return
        const payload = root.monitors.map((m, i) => {
            const placed = arrangement.positionFor(m.name)
            const selected = i === root.monitorIndex
            return {
                name: m.name,
                mode: selected && m.modes.length > root.resolutionIndex
                    ? m.modes[root.resolutionIndex] : root.currentMode(m),
                position: placed !== null ? placed : (m.x + "x" + m.y),
                scale: selected ? root.scaleValue.toFixed(2) : m.scale.toFixed(2),
                transform: selected ? root.orientationIndex : m.transform,
            }
        })
        applyProc.command = ["python3",
            Quickshell.shellPath("scripts/apply-monitor-layout.py"),
            JSON.stringify(payload)]
        applyProc.running = true
        root.dirty = false
        arrangement.dirty = false
    }

    Component.onCompleted: { vrrReadProc.running = true; refreshMonitors() }

    Column {
        id: col
        x: 24; y: 24
        width: root.width - 48
        spacing: 20

        SectionHeader {
            width: parent.width
            eyebrow: "Hardware"
            title: "Display & Monitors"
            description: "Resolution, refresh rate, scaling, arrangement and color comfort. Changes apply live via hyprctl eval and persist to monitors.lua."
        }

        SettingsSection {
            title: "Monitor"
            SettingsRow {
                label: "Monitor"
                visible: root.monitorNames.length > 1
                MSelect {
                    options: root.monitorNames
                    currentIndex: root.monitorIndex
                    onSelected: (i) => {
                        root.monitorIndex = i
                        arrangement.selectedIndex = i
                        root.syncFromMonitor()
                    }
                }
            }
            SettingsRow {
                label: "Resolution & refresh rate"
                MSelect {
                    options: root.monitor ? root.monitor.modes.map(m => m.replace("x", " × ").replace("@", " @ ")) : ["—"]
                    currentIndex: root.resolutionIndex
                    onSelected: (i) => { root.resolutionIndex = i; root.dirty = true }
                }
            }
            LabeledSlider {
                width: parent.width
                label: "Scale"
                maxValue: 2.0
                valueText: Math.round(root.scaleValue * 100) + "%"
                value: root.scaleValue
                onMoved: (v) => { root.scaleValue = v; root.dirty = true }
            }
            SettingsRow {
                label: "Orientation"
                description: "Preview rotation immediately. Confirm within 15s or it reverts automatically."
                SegmentedButton {
                    enabled: !evalProc.running && !applyProc.running
                    options: root.orientationNames
                    currentIndex: root.orientationIndex
                    onSelected: (i) => { root.orientationIndex = i; root.setTransform(i) }
                }
            }
            SettingsRow {
                label: "Variable refresh rate"
                description: "Reduce tearing for variable framerate content."
                MSwitch {
                    enabled: !evalProc.running && !applyProc.running
                    checked: root.vrr
                    onToggled: (c) => { root.vrr = c; root.setVrr(c) }
                }
            }

            Row {
                width: parent.width
                spacing: 12
                layoutDirection: Qt.RightToLeft

                MButton {
                    text: root.dirty ? "Apply" : "Applied"
                    iconName: "check"
                    variant: root.dirty ? "filled" : "tonal"
                    enabled: !evalProc.running && !applyProc.running
                    onClicked: root.applyAll()
                }
                MButton {
                    text: "Revert"
                    iconName: "undo"
                    variant: "text"
                    enabled: !evalProc.running && !applyProc.running
                    onClicked: root.revertMonitor()
                }
            }
        }

        // Only worth showing with something to arrange — a single monitor has
        // no relative position.
        SettingsSection {
            title: "Arrangement"
            visible: root.monitors.length > 1

            Text {
                width: parent.width
                text: "Drag a display to set where it sits relative to the others. "
                    + "Edges snap to neighbours; the top-left of the desktop is pinned to 0×0."
                color: Material3.on.surfaceVariant
                font.family: Material3.fontFamily
                font.pixelSize: Material3.labelSize
                wrapMode: Text.WordWrap
            }

            MonitorArrangement {
                id: arrangement
                width: parent.width
                monitors: root.monitors
                onSelectedIndexChanged: {
                    // Keep the canvas selection and the settings above in
                    // sync — clicking a rectangle is the natural way to pick
                    // which monitor the resolution/scale controls act on.
                    if (selectedIndex >= 0 && selectedIndex !== root.monitorIndex) {
                        root.monitorIndex = selectedIndex
                        root.syncFromMonitor()
                    }
                }
            }

            Row {
                width: parent.width
                spacing: 12
                layoutDirection: Qt.RightToLeft

                MButton {
                    text: arrangement.dirty ? "Apply layout" : "Applied"
                    iconName: "check"
                    variant: arrangement.dirty ? "filled" : "tonal"
                    enabled: !evalProc.running && !applyProc.running
                    onClicked: root.applyAll()
                }
                MButton {
                    text: "Auto-arrange"
                    iconName: "tune"
                    variant: "outlined"
                    onClicked: arrangement.autoArrange()
                }
                MButton {
                    text: "Reset"
                    iconName: "undo"
                    variant: "text"
                    onClicked: arrangement.reset()
                }
            }
        }

        SettingsSection {
            title: "Night light"
            SettingsRow {
                label: "Enable night light"
                description: "Shift colors warmer to ease eye strain. Applies immediately and survives closing this window."
                MSwitch {
                    checked: NightLight.enabled
                    onToggled: (c) => NightLight.setEnabled(c)
                }
            }
            LabeledSlider {
                id: warmth
                width: parent.width
                label: "Strength"
                // Kelvin is the number that actually matters here, so show it
                // alongside the abstract percentage.
                valueText: Math.round(NightLight.strength * 100) + "%  ·  "
                           + NightLight.temperature + "K"
                value: NightLight.strength
                fillColor: Material3.tertiary
                onMoved: (v) => NightLight.strength = v
                onCommitted: (v) => NightLight.setStrength(v)

                Binding {
                    target: warmth
                    property: "value"
                    value: NightLight.strength
                    when: !warmth.dragging
                }
            }
        }
    }

    // Timed confirmation modal pinned to the Flickable viewport so users
    // always have an obvious 15-second Apply/Revert prompt after rotating.
    Item {
        id: confirmOverlay
        readonly property bool editorial: Material3.chromeEdges
        x: root.contentX
        y: root.contentY
        width: root.width
        height: root.height
        z: 100
        visible: opacity > 0.01
        opacity: root.confirmOpen ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: Material3.durationShort
                easing.type: Easing.OutCubic
            }
        }

        Rectangle {
            anchors.fill: parent
            color: Material3.withAlpha(Material3.background, 0.62)
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.AllButtons
            onClicked: root.revertMonitor()
            onWheel: (wheel) => wheel.accepted = true
        }

        Glow {
            visible: !confirmOverlay.editorial
            anchors.fill: confirmPanel
            color: Material3.primary
            cornerRadius: Material3.shapeMD
            spread: 8
            strength: 0.16
        }

        Rectangle {
            id: confirmPanel
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(parent.width - 48, confirmOverlay.editorial ? 400 : 380)
            height: confirmLayout.implicitHeight + (confirmOverlay.editorial ? 52 : 44)
            color: confirmOverlay.editorial
                ? Material3.withAlpha(Material3.surfaceContainerHigh, 0.97)
                : Material3.surfaceContainerHighest
            radius: confirmOverlay.editorial ? 24 : Material3.shapeMD
            border.width: 1
            border.color: confirmOverlay.editorial
                ? Material3.withAlpha(Material3.on.surface, 0.1)
                : Material3.withAlpha(Material3.primary, 0.4)

            ChromeEdge {
                visible: confirmOverlay.editorial && Material3.chromeEdges
                radius: confirmPanel.radius
                restIntensity: 0.4
            }

            y: (parent.height - height) / 2 + (root.confirmOpen ? 0 : 10)
            Behavior on y {
                enabled: !Material3.reduceMotion
                NumberAnimation {
                    duration: Material3.durationShort
                    easing.type: Easing.OutCubic
                }
            }

            // Swallow clicks on the panel card so only the scrim reverts.
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
            }

            Column {
                id: confirmLayout
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: confirmOverlay.editorial ? 26 : 22
                spacing: 14

                Rectangle {
                    visible: confirmOverlay.editorial
                    width: 46; height: 46; radius: 23
                    color: Material3.withAlpha(Material3.primary, 0.14)
                    border.width: 1
                    border.color: Material3.withAlpha(Material3.primary, 0.3)
                    Icon {
                        anchors.centerIn: parent
                        name: "monitor"
                        size: 20
                        color: Material3.primary
                    }
                }
                Text {
                    visible: confirmOverlay.editorial
                    text: "Keep display orientation?"
                    color: Material3.on.surface
                    font.family: Material3.fontFamily
                    font.pixelSize: 22
                    font.weight: Font.Normal
                }

                Row {
                    visible: !confirmOverlay.editorial
                    spacing: 10
                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "monitor"
                        size: 22
                        color: Material3.primary
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "KEEP DISPLAY ORIENTATION?"
                        color: Material3.on.surface
                        font.family: Material3.fontFamilyMono
                        font.pixelSize: Material3.titleSize
                        font.letterSpacing: 1.4
                    }
                }

                Text {
                    width: parent.width
                    text: (root.confirmMonitorName ? root.confirmMonitorName + " " : "Display ")
                        + "rotated from " + root.confirmPreviousAngle
                        + " to " + root.confirmNextAngle
                        + ". Reverting in " + root.secondsLeft + "s.\nEnter to apply  ·  Esc to revert."
                    color: Material3.on.surfaceVariant
                    font.family: Material3.fontFamily
                    font.pixelSize: Material3.bodySize
                    wrapMode: Text.WordWrap
                }

                Rectangle {
                    width: parent.width
                    height: 4
                    radius: 2
                    color: Material3.withAlpha(Material3.on.surface, 0.12)
                    clip: true

                    Rectangle {
                        height: parent.height
                        radius: 2
                        color: Material3.primary
                        width: parent.width * Math.max(0, Math.min(1, root.secondsLeft / root.confirmDurationSeconds))
                        Behavior on width {
                            enabled: root.confirmOpen && !Material3.reduceMotion
                            NumberAnimation {
                                duration: 950
                                easing.type: Easing.Linear
                            }
                        }
                    }
                }

                Row {
                    anchors.right: parent.right
                    spacing: 10

                    MButton {
                        text: "Revert"
                        iconName: "undo"
                        variant: "outlined"
                        onClicked: root.revertMonitor()
                    }
                    MButton {
                        text: "Apply"
                        iconName: "check"
                        variant: "filled"
                        onClicked: root.keepAndApply()
                    }
                }
            }
        }
    }
}
