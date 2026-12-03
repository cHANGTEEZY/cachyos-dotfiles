import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Hyprland
import "../components"
import "../services"
import "../themes"

// The launcher: one panel for finding things, with two modes.
//
//   apps       SUPER+SPACE  applications, system actions (lock, restart…),
//                           a calculator, and `> …` to run a shell command
//   clipboard  SUPER+V      what was copied: search it, copy it back, delete
//
// This file is the controller and the window. It turns whichever mode is
// showing into one list of `rows` and knows what activating or removing a
// row means; the views only draw rows and forward keys to `handleKey`. There
// are two views: the glass spotlight (Spotlight.qml) for editorial themes,
// and the bracketed console panel below for the others.
//
// A row:
//   source     "app" | "action" | "calc" | "run" | "clip"
//   key        unique within the list
//   title, detail
//   icon       themed icon path, or ""
//   iconName   icon-font glyph name, used when there is no `icon`
//   glyph      plain character, used when there is neither
//   thumbKey   ClipboardHistory.thumbs key of an image preview, or ""
//   swatch     a colour to show instead of an icon, or ""
//   tall       has a thumbnail, so the row is taller
//   wrap       title may run to two lines
//   removable  Delete removes it
//   hint       what Return does to it: "Open", "Copy", "Run"
//   payload    the thing itself
PanelWindow {
    id: root

    property bool opened: false
    property string mode: "apps"
    readonly property bool clipMode: mode === "clipboard"

    // Follows focus. A single un-screened PanelWindow lands on whichever
    // output Wayland hands it (here, always the left-hand monitor), so the
    // launcher would open on the screen you are not looking at.
    function focusedScreen() {
        const mon = Hyprland.focusedMonitor
        if (!mon) return null
        const screens = Quickshell.screens
        for (let i = 0; i < screens.length; i++)
            if (screens[i].name === mon.name) return screens[i]
        return null
    }

    // Editorial themes use the spotlight (Spotlight.qml): the dock capsule
    // moving to the centre of the screen and opening into the search panel.
    readonly property bool editorial: Material3.chromeEdges

    // The views own the text field. This asks whichever is showing to empty
    // it and take the keyboard.
    signal inputReset()

    function _enter(m) {
        root.mode = m === "clipboard" ? "clipboard" : "apps"
        root.confirm = null
        root.copiedKey = ""
        root.query = ""
        root.selectedIndex = 0
        if (root.clipMode) ClipboardHistory.refresh()
        root.inputReset()
    }

    function open(m) {
        const target = root.focusedScreen()
        if (target) root.screen = target
        closeTimer.stop()
        root.opened = true
        if (root.editorial) spotlight.openFrom(root.screen ? root.screen.name : "")
        root._enter(m)
    }
    function close() {
        if (!root.opened) return
        closeTimer.stop()
        root.opened = false
        root.confirm = null
        if (root.editorial) spotlight.closeToDock()
    }
    function setMode(m) {
        if (!root.opened || m === root.mode) return
        closeTimer.stop()
        root._enter(m)
    }
    // Opens on a mode, or switches to it when the panel is already up.
    function show(m) { root.opened ? root.setMode(m || "apps") : root.open(m) }
    // What the key binds call: the key of the mode that is showing closes
    // the panel, the other mode's key switches to it.
    function toggle(m) {
        const want = m || "apps"
        if (!root.opened) root.open(want)
        else if (root.mode === want) root.close()
        else root.setMode(want)
    }

    IpcHandler {
        target: "launcher"
        function toggle(): void { root.toggle("apps") }
        function open(): void { root.show("apps") }
        function close(): void { root.close() }
    }
    IpcHandler {
        target: "clipboard"
        function toggle(): void { root.toggle("clipboard") }
        function open(): void { root.show("clipboard") }
        function close(): void { root.close() }
    }

    // Drives both the reveal animation and `visible`: bound straight to
    // `opened`, the window would vanish before it could animate out.
    property real showProgress: opened ? 1 : 0
    Behavior on showProgress {
        NumberAnimation {
            duration: Material3.reduceMotion ? 0 : Material3.durationShort
            easing.type: Easing.OutCubic
        }
    }

    visible: root.editorial ? spotlight.active : showProgress > 0.01

    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    // Exclusive, not OnDemand: the launcher is modal by nature and typing
    // must not leak through to whatever is behind it.
    WlrLayershell.keyboardFocus: root.opened
        ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-launcher"

    color: "transparent"

    // ── Query state ──────────────────────────────────────────────
    // Set by whichever search field is showing.
    property string query: ""
    readonly property bool runMode: !root.clipMode && root.query.startsWith(">")
    readonly property string runCommand: root.runMode
        ? root.query.slice(1).trim() : root.query.trim()

    // Which row is highlighted. Owned here rather than read off the
    // ListView's `currentIndex`: that resets to -1 whenever the model object
    // is replaced, which `rows` does on every keystroke, and the reset does
    // not always coincide with a count change — so the highlight would
    // vanish and Return would have nothing to act on.
    property int selectedIndex: 0

    // How often each entry has been launched from here, by desktop-entry id.
    // Pure text scoring cannot separate "Thunar File Manager" from "Thunar
    // Preferences" — both are prefix matches and the shorter name wins on a
    // tie-break that means nothing. What you actually open is the only signal
    // that distinguishes them, so the launcher records it.
    FileView {
        id: usageFile
        path: Quickshell.shellPath("launcher.json")
        // Missing until the first save; defaults apply.
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        adapter: JsonAdapter {
            id: usage
            property var counts: ({})
        }
    }

    function usageCount(entry) {
        const c = usage.counts
        if (!c || !entry || !entry.id) return 0
        return c[entry.id] || 0
    }

    function bumpUsage(entry) {
        if (!entry || !entry.id) return
        // Reassign rather than mutate in place: JsonAdapter only notices a
        // new object, not a changed key inside the existing one.
        const next = Object.assign({}, usage.counts)
        next[entry.id] = (next[entry.id] || 0) + 1
        usage.counts = next
        usageFile.writeAdapter()
    }

    // Capped so a long-favoured app can still be displaced by a better text
    // match — the boost breaks ties inside a tier, it does not outrank one.
    function usageBoost(entry) {
        return Math.min(root.usageCount(entry), 8) * 12
    }

    AppSearch { id: search }
    SystemActions { id: actions }
    Calculator {
        id: calc
        input: root.opened && !root.clipMode ? root.query : ""
    }

    // ── Rows ─────────────────────────────────────────────────────
    function _row(fields) {
        return Object.assign({
            source: "", key: "", title: "", detail: "", icon: "", iconName: "",
            glyph: "", thumbKey: "", swatch: "", tall: false, wrap: false,
            removable: false, pinnable: false, pinned: false, hint: "Open", payload: null
        }, fields)
    }

    function _appRow(entry) {
        return root._row({
            source: "app", key: "app:" + entry.id,
            title: entry.name || "",
            detail: entry.genericName || entry.comment || "",
            icon: entry.icon ? Quickshell.iconPath(entry.icon, true) : "",
            pinnable: true,
            pinned: DockPins.contains(entry.id),
            payload: entry
        })
    }

    // The list is capped because every row looks up a themed icon, and
    // nobody arrows through 300 entries. `total` is the uncapped count, so
    // the header still reports how many matched.
    readonly property int maxRows: 40

    // Apps mode, before the calculator's answer is put on top.
    //   rows      what to list
    //   total     how many matched
    //   guessed   nothing matched properly; the rows are near-misses
    readonly property var _found: {
        if (root.clipMode || root.runMode) return { rows: [], total: 0, guessed: false }

        const all = DesktopEntries.applications
            ? DesktopEntries.applications.values : []
        const visible = all.filter(e => !e.noDisplay)
        const needle = root.query.trim().toLowerCase()

        // With no query, lead with what actually gets launched — an
        // alphabetical wall means the first thing you see is whatever starts
        // with "A", which is never what you wanted.
        if (needle === "") {
            const sorted = [...visible].sort((a, b) =>
                root.usageCount(b) - root.usageCount(a)
                || (a.name || "").localeCompare(b.name || ""))
            return {
                rows: sorted.slice(0, root.maxRows).map(e => root._appRow(e)),
                total: sorted.length, guessed: false
            }
        }

        const scored = []
        for (let i = 0; i < visible.length; i++) {
            const s = search.score(visible[i], needle)
            if (s >= 0)
                scored.push({
                    entry: visible[i], action: null, name: visible[i].name || "",
                    tier: search.tierOf(s), score: s + root.usageBoost(visible[i])
                })
        }
        for (let i = 0; i < actions.all.length; i++) {
            const s = search.score(actions.all[i], needle)
            // Guesses are for app names. An action is only offered when the
            // query really names it, and sits below the apps of its tier.
            if (s >= 0 && search.tierOf(s) > search.fuzzyTier)
                scored.push({
                    entry: null, action: actions.all[i], name: actions.all[i].name,
                    tier: search.tierOf(s), score: search.tierOf(s) * 1000 - 1
                })
        }
        scored.sort((a, b) => b.score - a.score || a.name.localeCompare(b.name))

        return {
            rows: scored.slice(0, root.maxRows).map(s => s.entry
                ? root._appRow(s.entry)
                : root._row({
                    source: "action", key: "action:" + s.action.id,
                    title: s.action.name, detail: s.action.detail,
                    iconName: s.action.iconName, hint: "Run", payload: s.action
                })),
            total: scored.length,
            guessed: scored.length > 0 && scored[0].tier <= search.fuzzyTier
        }
    }

    readonly property var _appRows: {
        const out = []
        if (root.clipMode) return out

        const run = root._row({
            source: "run", key: "run", title: root.runCommand,
            detail: "Run as a shell command", glyph: "$", hint: "Run",
            payload: root.runCommand
        })
        if (root.runMode) return root.runCommand !== "" ? [run] : out

        if (calc.answer !== "")
            out.push(root._row({
                source: "calc", key: "calc", title: calc.answer,
                detail: calc.expression + " =", glyph: "=", hint: "Copy",
                payload: calc.answer
            }))
        for (let i = 0; i < root._found.rows.length; i++) out.push(root._found.rows[i])

        // A query that matches no application also offers to run itself, so
        // a typo'd app name and a deliberate command land in the same place.
        // Not for arithmetic: Return on "2+2" before the answer is in must
        // not run it as a command.
        if (root.runCommand !== "" && calc.expression === ""
                && (root._found.total === 0 || root._found.guessed))
            out.push(run)
        return out
    }

    readonly property var _clipIcons: ({ link: "link", file: "folder", image: "image" })
    readonly property var _clipRows: {
        if (!root.clipMode) return []
        const needle = root.query.trim().toLowerCase()
        const out = []
        const all = ClipboardHistory.entries
        for (let i = 0; i < all.length; i++) {
            const e = all[i]
            const image = e.kind === "image"
            if (needle !== "" && !e.text.toLowerCase().includes(needle)
                    && !(image && e.detail.toLowerCase().includes(needle)))
                continue
            out.push(root._row({
                source: "clip", key: "clip:" + e.id,
                title: e.text, detail: e.detail,
                iconName: root._clipIcons[e.kind] || "notes",
                thumbKey: e.thumbKey,
                swatch: e.kind === "color" ? e.text.trim() : "",
                tall: image && e.thumbKey !== "", wrap: !image,
                removable: true, hint: "Copy", payload: e
            }))
        }
        return out
    }

    readonly property var rows: root.clipMode ? root._clipRows : root._appRows

    // A delete, a new filter or a late calculator answer can leave the
    // selection past the end.
    onRowsChanged: {
        if (root.selectedIndex > root.rows.length - 1)
            root.selectedIndex = Math.max(0, root.rows.length - 1)
    }

    // ── What the views say around the list ───────────────────────
    readonly property string placeholder: root.clipMode
        ? "Search clipboard history"
        : "Search apps, calculate, or type > to run a command"

    readonly property string countText: {
        if (root.clipMode) {
            const total = ClipboardHistory.entries.length
            if (root.query.trim() !== "") return root.rows.length + " of " + total
            return total + (total === 1 ? " item" : " items")
        }
        if (root.runMode) return "command"
        const n = root._found.total + (calc.answer !== "" ? 1 : 0)
        if (root.query.trim() === "") return n + (n === 1 ? " app" : " apps")
        return n + (n === 1 ? " result" : " results")
    }

    // Two lines for the empty list: what is wrong, and a hint if there is one.
    readonly property var emptyText: {
        const q = root.query.trim()
        if (q !== "" && !root.runMode) return ["Nothing matches “" + q + "”", ""]
        if (root.clipMode) {
            if (!ClipboardHistory.loaded) return ["Loading…", ""]
            return ["Nothing copied yet", "Text and images you copy will show up here."]
        }
        if (root.runMode) return ["Type a command to run", ""]
        return ["No applications found", ""]
    }

    // [key, what it does] pairs for the footer.
    // With an app selected, Ctrl+D keeps it in the dock or takes it out.
    readonly property var selectedRow: root.rows[root.selectedIndex] || null
    readonly property var hints: {
        if (root.clipMode)
            return [["↑↓", "select"], ["↵", "copy"], ["del", "delete"], ["tab", "apps"], ["esc", "close"]]
        const out = [["↑↓", "select"], ["↵", "open"]]
        if (root.selectedRow && root.selectedRow.pinnable)
            out.push(["ctrl+d", root.selectedRow.pinned ? "unpin" : "pin"])
        out.push([">", "command"], ["tab", "clipboard"], ["esc", "close"])
        return out
    }

    // ── Acting on a row ──────────────────────────────────────────
    // The question in the footer, or null: { text, confirmText, run, stay }.
    // `confirmArmed` is which button Return presses. It starts on Cancel, so
    // Return alone never restarts the machine or empties the history.
    property var confirm: null
    property bool confirmArmed: false

    function ask(question) {
        root.confirmArmed = false
        root.confirm = question
    }
    function answer(yes) {
        const q = root.confirm
        root.confirm = null
        if (!q || !yes) return
        q.run()
        if (!q.stay) root.close()
    }

    // Key of the row that was just copied. It shows "Copied" for a moment,
    // then the panel closes.
    property string copiedKey: ""
    Timer {
        id: closeTimer
        interval: Material3.reduceMotion ? 120 : 380
        onTriggered: root.close()
    }
    function _copied(row) {
        root.copiedKey = row.key
        closeTimer.restart()
    }

    // Desktop entries marked Terminal=true (btop, nvim…) are programs with
    // no window of their own. `execute()` starts them without a terminal,
    // so they run unseen and never appear; those get one here.
    function _launch(entry) {
        if (!entry.runInTerminal) {
            entry.execute()
            return
        }
        const command = ["sh", "-c",
            'for t in "$TERMINAL" alacritty kitty foot ghostty wezterm; do\n'
            + '  [ -n "$t" ] && command -v "$t" >/dev/null 2>&1 && exec "$t" -e "$@"\n'
            + 'done', "sh"]
        const args = entry.command
        for (let i = 0; i < args.length; i++) command.push(args[i])
        const context = { command: command }
        if (entry.workingDirectory) context.workingDirectory = entry.workingDirectory
        Quickshell.execDetached(context)
    }

    function activate(index) {
        if (index !== undefined) root.selectedIndex = index
        const row = root.rows[root.selectedIndex]
        if (!row || root.copiedKey !== "" || root.confirm) return

        if (row.source === "app") {
            root.bumpUsage(row.payload)
            root._launch(row.payload)
            root.close()
        } else if (row.source === "run") {
            Quickshell.execDetached(["sh", "-c", row.payload])
            root.close()
        } else if (row.source === "calc") {
            Quickshell.execDetached(["wl-copy", "--", row.payload])
            root._copied(row)
        } else if (row.source === "clip") {
            ClipboardHistory.copy(row.payload)
            root._copied(row)
        } else if (row.source === "action") {
            const action = row.payload
            if (action.ask) {
                root.ask({ text: action.ask, confirmText: action.confirmText, run: action.run })
            } else {
                action.run()
                root.close()
            }
        }
    }

    // Keeps an app in the dock, or takes it out. The panel stays open.
    function togglePin(index) {
        const row = root.rows[index !== undefined ? index : root.selectedIndex]
        if (!row || !row.pinnable || root.confirm) return
        DockPins.toggle(row.payload.id)
    }

    function remove(index) {
        const row = root.rows[index !== undefined ? index : root.selectedIndex]
        if (!row || !row.removable || root.copiedKey !== "" || root.confirm) return
        ClipboardHistory.remove(row.payload)
    }

    function askWipe() {
        const n = ClipboardHistory.entries.length
        if (n === 0 || root.copiedKey !== "") return
        root.ask({
            text: "Delete all " + n + (n === 1 ? " item?" : " items?") + " This cannot be undone.",
            confirmText: "Delete all",
            run: () => ClipboardHistory.wipe(),
            // Stays open, on the now-empty list.
            stay: true
        })
    }

    function step(delta) {
        const count = root.rows.length
        if (count === 0) return
        root.selectedIndex = (root.selectedIndex + delta + count) % count
    }
    // Like step, but stops at the ends instead of wrapping.
    function jump(delta) {
        const last = root.rows.length - 1
        if (last < 0) return
        root.selectedIndex = Math.max(0, Math.min(last, root.selectedIndex + delta))
    }

    // Every key the search field gets comes through here first, so both
    // views behave the same. `field` is the TextInput, for the keys that
    // mean one thing while editing text and another when there is none.
    function handleKey(event, field) {
        const key = event.key
        const ctrl = !!(event.modifiers & Qt.ControlModifier)
        const shift = !!(event.modifiers & Qt.ShiftModifier)
        const enter = key === Qt.Key_Return || key === Qt.Key_Enter

        // A question is up: the keys answer it and nothing else happens.
        if (root.confirm) {
            if (key === Qt.Key_Escape) root.answer(false)
            else if (enter) root.answer(root.confirmArmed)
            else if (key === Qt.Key_Tab || key === Qt.Key_Backtab
                    || key === Qt.Key_Left || key === Qt.Key_Right)
                root.confirmArmed = !root.confirmArmed
            event.accepted = true
            return
        }

        let used = true
        if (key === Qt.Key_Escape) root.close()
        else if (enter) root.activate()
        else if (key === Qt.Key_Down || (ctrl && (key === Qt.Key_N || key === Qt.Key_J))) root.step(1)
        else if (key === Qt.Key_Up || (ctrl && (key === Qt.Key_P || key === Qt.Key_K))) root.step(-1)
        else if (key === Qt.Key_PageDown) root.jump(6)
        else if (key === Qt.Key_PageUp) root.jump(-6)
        else if (key === Qt.Key_Tab || key === Qt.Key_Backtab)
            root.setMode(root.clipMode ? "apps" : "clipboard")
        else if (ctrl && key === Qt.Key_1) root.setMode("apps")
        else if (ctrl && key === Qt.Key_2) root.setMode("clipboard")
        else if (ctrl && key === Qt.Key_D) {
            if (!event.isAutoRepeat) root.togglePin()
        } else if (key === Qt.Key_Home || key === Qt.Key_End) {
            // With text in the field these move the cursor, as they should;
            // with Ctrl, or an empty field, they go to the ends of the list.
            if (ctrl || field.text === "") root.jump(key === Qt.Key_Home ? -root.rows.length : root.rows.length)
            else used = false
        } else if (key === Qt.Key_Delete && root.clipMode) {
            if (ctrl && shift) {
                root.askWipe()
            } else if (!shift && (field.cursorPosition < field.text.length || field.selectedText !== "")) {
                // Plain Delete still edits the search text while there is
                // something to the right of the cursor.
                used = false
            } else if (!event.isAutoRepeat) {
                // Never on key repeat: holding the key down must not eat
                // through the history.
                root.remove()
            }
        } else {
            used = false
        }
        if (used) event.accepted = true
    }

    // ── Views ────────────────────────────────────────────────────
    Spotlight {
        id: spotlight
        launcher: root
        visible: root.editorial
    }

    // Scrim for the console panel.
    Rectangle {
        anchors.fill: parent
        visible: !root.editorial
        color: Material3.withAlpha(Material3.background, 0.55)
        opacity: root.showProgress

        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }
    }

    // ── Console panel ────────────────────────────────────────────
    // Framed as a command console rather than a menu: a bracketed panel with
    // a `▸` prompt, a live count in the header, and key hints along the
    // bottom edge. Text only: clipboard images are listed, not previewed.
    Item {
        id: panelWrap
        visible: !root.editorial
        width: Math.min(parent.width - 80, 680)
        height: panel.height
        anchors.horizontalCenter: parent.horizontalCenter

        // Sits above centre — a launcher that grows downward from a fixed
        // point keeps the prompt still while results appear, instead of
        // sliding the whole panel every keystroke.
        y: parent.height * 0.22 + (1 - root.showProgress) * 12
        opacity: root.showProgress

        Glow {
            anchors.fill: panel
            color: Material3.primary
            cornerRadius: Material3.shapeSM
            spread: 10
            strength: 0.14
        }

        Rectangle {
            id: panel
            width: parent.width
            height: layout.implicitHeight
            color: Material3.surfaceContainer
            radius: Material3.shapeSM
            border.width: 1
            border.color: Material3.withAlpha(Material3.primary, 0.4)

            // Clicks on the panel's own blank areas stop here instead of
            // reaching the scrim and closing it.
            MouseArea { anchors.fill: parent }

            // Corner brackets, same reticle framing as the bar and the
            // confirmation dialog.
            Repeater {
                model: 4

                Item {
                    required property int index
                    readonly property bool leftSide: index % 2 === 0
                    readonly property bool topSide: index < 2

                    width: 14
                    height: 14
                    anchors.left: leftSide ? parent.left : undefined
                    anchors.right: leftSide ? undefined : parent.right
                    anchors.top: topSide ? parent.top : undefined
                    anchors.bottom: topSide ? undefined : parent.bottom
                    anchors.margins: -1

                    Rectangle {
                        width: parent.width
                        height: 2
                        color: Material3.primary
                        anchors.top: topSide ? parent.top : undefined
                        anchors.bottom: topSide ? undefined : parent.bottom
                    }
                    Rectangle {
                        width: 2
                        height: parent.height
                        color: Material3.primary
                        anchors.left: leftSide ? parent.left : undefined
                        anchors.right: leftSide ? undefined : parent.right
                    }
                }
            }

            Column {
                id: layout
                width: parent.width

                // ── Header ───────────────────────────────────────
                Item {
                    width: parent.width
                    height: 30

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 18
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.clipMode ? "sys://clipboard"
                            : root.runMode ? "sys://exec" : "sys://apps"
                        color: Material3.on.surfaceVariant
                        font.family: Material3.fontFamilyMono
                        font.pixelSize: Material3.labelSize
                        font.letterSpacing: 1.4
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: 18
                        anchors.verticalCenter: parent.verticalCenter
                        text: "[ " + root.countText.toUpperCase() + " ]"
                        color: Material3.tertiary
                        font.family: Material3.fontFamilyMono
                        font.pixelSize: Material3.labelSize
                        font.letterSpacing: 1.2
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Material3.outlineVariant
                }

                // ── Prompt ───────────────────────────────────────
                Item {
                    width: parent.width
                    height: 60

                    Text {
                        id: caret
                        anchors.left: parent.left
                        anchors.leftMargin: 18
                        anchors.verticalCenter: parent.verticalCenter
                        text: "▸"
                        color: Material3.primary
                        font.family: Material3.fontFamilyMono
                        font.pixelSize: Material3.titleSize
                    }

                    TextInput {
                        id: input
                        anchors.left: caret.right
                        anchors.leftMargin: 12
                        anchors.right: parent.right
                        anchors.rightMargin: 18
                        anchors.verticalCenter: parent.verticalCenter

                        color: Material3.on.surface
                        font.family: Material3.fontFamilyMono
                        font.pixelSize: Material3.titleSize
                        selectionColor: Material3.withAlpha(Material3.primary, 0.35)
                        selectedTextColor: Material3.on.surface
                        clip: true

                        // A block cursor rather than the default I-beam —
                        // the single strongest terminal cue available, and
                        // it reads at this type size where a hairline does
                        // not.
                        cursorDelegate: Rectangle {
                            width: 9
                            color: Material3.primary
                            visible: input.activeFocus

                            SequentialAnimation on opacity {
                                running: input.activeFocus
                                loops: Animation.Infinite
                                NumberAnimation { to: 0.15; duration: 520 }
                                NumberAnimation { to: 1.0; duration: 520 }
                            }
                        }

                        // Typing always restarts selection at the top: the
                        // old highlight position means nothing against a new
                        // result set.
                        onTextChanged: {
                            root.query = text
                            root.selectedIndex = 0
                        }

                        Keys.onPressed: (event) => root.handleKey(event, input)

                        Connections {
                            target: root
                            enabled: !root.editorial
                            function onInputReset() {
                                input.text = ""
                                input.forceActiveFocus()
                            }
                            function onSelectedIndexChanged() {
                                list.positionViewAtIndex(root.selectedIndex, ListView.Contain)
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            // Clears the block cursor, which sits at x=0 and
                            // otherwise overprints the first character.
                            anchors.leftMargin: 15
                            visible: input.text === ""
                            text: root.placeholder.toLowerCase() + "…"
                            color: Material3.withAlpha(Material3.on.surfaceVariant, 0.7)
                            font.family: Material3.fontFamilyMono
                            font.pixelSize: Material3.bodySize
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Material3.outlineVariant
                    visible: list.height > 0
                }

                // ── Rows ─────────────────────────────────────────
                ListView {
                    id: list
                    width: parent.width
                    height: Math.min(364, contentHeight)
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: root.rows

                    // One highlight for the whole list, flowing between rows
                    // instead of each row lighting up on its own. It lives in
                    // the content item, beneath the rows, so it scrolls with
                    // them. Rows have a fixed height, so the target is just
                    // index * height.
                    LiquidSpan {
                        id: hlSpan
                        from: root.selectedIndex * 52
                        to: from + 52
                    }
                    Rectangle {
                        parent: list.contentItem
                        visible: root.rows.length > 0
                        x: 6
                        width: list.width - 12
                        y: hlSpan.a
                        height: hlSpan.b - hlSpan.a
                        radius: Material3.shapeMD
                        color: Material3.withAlpha(Material3.primary, 0.12)

                        Rectangle {
                            width: 2
                            height: parent.height - 12
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            radius: 1
                            color: Material3.primary
                        }
                        ChromeEdge { radius: parent.radius; restIntensity: 0.8 }
                    }

                    delegate: ResultRow {
                        required property var modelData
                        required property int index

                        width: list.width
                        name: modelData.title
                        detail: modelData.detail
                        iconSource: modelData.icon
                        glyph: modelData.glyph !== "" ? modelData.glyph
                            : modelData.source === "clip" ? "¶" : ""
                        hint: root.copiedKey === modelData.key ? "✓ COPIED"
                            : (modelData.pinned ? "IN DOCK   " : "") + "↵ " + modelData.hint.toUpperCase()
                        selected: root.selectedIndex === index
                        ownHighlight: false

                        onActivated: root.activate(index)
                    }
                }

                // ── Empty state ──────────────────────────────────
                Item {
                    width: parent.width
                    height: visible ? 56 : 0
                    visible: root.rows.length === 0

                    Text {
                        anchors.centerIn: parent
                        text: root.emptyText[0].toLowerCase()
                        color: Material3.on.surfaceVariant
                        font.family: Material3.fontFamilyMono
                        font.pixelSize: Material3.labelSize
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Material3.outlineVariant
                }

                // ── Key hints, or the question ───────────────────
                Item {
                    width: parent.width
                    height: 28

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 18
                        anchors.right: parent.right
                        anchors.rightMargin: 18
                        anchors.verticalCenter: parent.verticalCenter
                        elide: Text.ElideRight
                        text: {
                            if (root.confirm) {
                                const no = root.confirmArmed ? "  cancel  " : "[ CANCEL ]"
                                const yes = root.confirmArmed
                                    ? "[ " + root.confirm.confirmText.toUpperCase() + " ]"
                                    : "  " + root.confirm.confirmText.toLowerCase() + "  "
                                return root.confirm.text + "  " + no + " " + yes + "  tab ↵"
                            }
                            let out = root.hints.map(h => h[0] + " " + h[1]).join("   ")
                            if (root.clipMode) out += "   ctrl+shift+del clear all"
                            return out
                        }
                        color: root.confirm ? Material3.on.surface
                            : Material3.withAlpha(Material3.on.surfaceVariant, 0.65)
                        font.family: Material3.fontFamilyMono
                        font.pixelSize: Material3.labelSize
                        font.letterSpacing: 1.0
                    }
                }
            }
        }
    }
}
