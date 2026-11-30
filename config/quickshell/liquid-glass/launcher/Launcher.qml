import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Hyprland
import "../components"
import "../themes"

// Application launcher — the SUPER+SPACE surface, replacing rofi.
//
// Framed as a command console rather than a menu: a bracketed panel with a
// `▸` prompt, a live result count in the header, and key hints along the
// bottom edge. Two modes, switched by what you type rather than by a mode
// key, since rofi's mode cycling was never visible in the UI anyway:
//
//   (default)  fuzzy search over .desktop entries
//   > …        run the rest of the line as a shell command
//
// A query that matches no application also offers to run itself, so a typo'd
// app name and a deliberate command land in the same place.
PanelWindow {
    id: root

    property bool opened: false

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

    function open() {
        const target = root.focusedScreen()
        if (target) root.screen = target
        root.opened = true
        root.selectedIndex = 0
        if (root.editorial) {
            spotlight.openFrom(root.screen ? root.screen.name : "")
        } else {
            input.text = ""
            input.forceActiveFocus()
        }
    }
    function close() {
        if (!root.opened) return
        root.opened = false
        if (root.editorial) spotlight.closeToDock()
    }
    function toggle() { root.opened ? root.close() : root.open() }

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
    readonly property bool runMode: root.query.startsWith(">")
    readonly property string runCommand: root.runMode
        ? root.query.slice(1).trim() : root.query.trim()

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

    // Scored match over name / generic name / comment. Deliberately simple:
    // rank by *where* the query lands, not by an edit distance — for a list
    // this size "starts with what I typed" is the only ordering anyone
    // actually predicts.
    function scoreEntry(entry, needle) {
        const name = (entry.name || "").toLowerCase()
        if (name === needle) return 1000
        if (name.startsWith(needle)) return 800 - name.length

        // Word-start match: "web" finds "Firefox Web Browser".
        const words = name.split(/[\s\-_]+/)
        for (let i = 0; i < words.length; i++)
            if (words[i].startsWith(needle)) return 600 - i

        if (name.includes(needle)) return 400
        const generic = (entry.genericName || "").toLowerCase()
        if (generic.includes(needle)) return 300
        const comment = (entry.comment || "").toLowerCase()
        if (comment.includes(needle)) return 100
        return -1
    }

    // Which row is highlighted. Owned here rather than read off the
    // ListView's `currentIndex`: that resets to -1 whenever the model object
    // is replaced, which `results` does on every keystroke, and the reset
    // does not always coincide with a count change — so the highlight would
    // vanish and Return would have nothing to launch.
    property int selectedIndex: 0

    // Full match set — the header reports this, so a capped list still shows
    // the true number of matches rather than the cap.
    readonly property var allResults: {
        if (root.runMode) return []

        const all = DesktopEntries.applications
            ? DesktopEntries.applications.values : []
        const needle = root.query.trim().toLowerCase()

        const visible = all.filter(e => !e.noDisplay)
        // With no query, lead with what actually gets launched — an
        // alphabetical wall means the first thing you see is whatever starts
        // with "A", which is never what you wanted.
        if (needle === "") {
            return [...visible].sort((a, b) =>
                root.usageCount(b) - root.usageCount(a)
                || (a.name || "").localeCompare(b.name || ""))
        }

        const scored = []
        for (let i = 0; i < visible.length; i++) {
            const s = root.scoreEntry(visible[i], needle)
            if (s >= 0)
                scored.push({
                    entry: visible[i],
                    score: s + root.usageBoost(visible[i])
                })
        }
        scored.sort((a, b) => b.score - a.score
            || (a.entry.name || "").localeCompare(b.entry.name || ""))
        return scored.map(s => s.entry)
    }

    // What the list actually renders. Capped because the delegate builds a
    // themed icon lookup per row, and nobody arrows through 300 entries.
    readonly property var results: root.allResults.slice(0, 40)

    // The shell-command row, shown in explicit run mode or as the fallback
    // when nothing matched. It is not part of `results`, so it gets its own
    // index one past the end of the list.
    readonly property bool showRunRow:
        root.runCommand !== "" && (root.runMode || root.allResults.length === 0)
    readonly property bool runRowSelected:
        root.showRunRow && (root.runMode || root.selectedIndex >= root.results.length)

    function activate() {
        if (root.runRowSelected) {
            Quickshell.execDetached(["sh", "-c", root.runCommand])
            root.close()
            return
        }
        const entry = root.results[root.selectedIndex]
        if (!entry) return
        root.bumpUsage(entry)
        entry.execute()
        root.close()
    }

    function step(delta) {
        const count = root.results.length + (root.showRunRow ? 1 : 0)
        if (count === 0) return
        root.selectedIndex = (root.selectedIndex + delta + count) % count
        if (root.editorial) spotlight.ensureVisible(root.selectedIndex)
        else list.positionViewAtIndex(
            Math.min(root.selectedIndex, root.results.length - 1),
            ListView.Contain)
    }

    IpcHandler {
        target: "launcher"
        function toggle(): void { root.toggle() }
        function open(): void { root.open() }
        function close(): void { root.close() }
    }

    // ── Scrim ────────────────────────────────────────────────────
    Spotlight {
        id: spotlight
        launcher: root
        visible: root.editorial
    }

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
                        text: root.runMode ? "sys://exec" : "sys://apps"
                        color: Material3.on.surfaceVariant
                        font.family: Material3.fontFamilyMono
                        font.pixelSize: Material3.labelSize
                        font.letterSpacing: 1.4
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: 18
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.runMode
                            ? "[ SHELL ]"
                            : "[ " + root.allResults.length + " ]"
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

                        Keys.onDownPressed: root.step(1)
                        Keys.onUpPressed: root.step(-1)
                        Keys.onEscapePressed: root.close()
                        Keys.onReturnPressed: root.activate()
                        Keys.onEnterPressed: root.activate()
                        Keys.onTabPressed: root.step(1)

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            // Clears the block cursor, which sits at x=0 and
                            // otherwise overprints the first character.
                            anchors.leftMargin: 15
                            visible: input.text === ""
                            text: "search applications…  ( > for a command )"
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
                    visible: list.height > 0 || root.showRunRow
                }

                // ── Results ──────────────────────────────────────
                ListView {
                    id: list
                    width: parent.width
                    height: Math.min(360, contentHeight)
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: root.results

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
                        visible: !root.runRowSelected && root.results.length > 0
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
                        name: modelData.name || ""
                        detail: modelData.genericName || modelData.comment || ""
                        iconSource: modelData.icon
                            ? Quickshell.iconPath(modelData.icon, true) : ""
                        selected: !root.runRowSelected && root.selectedIndex === index
                        ownHighlight: false

                        onActivated: {
                            root.selectedIndex = index
                            root.activate()
                        }
                    }
                }

                // ── Shell-command row ────────────────────────────
                ResultRow {
                    width: parent.width
                    visible: root.showRunRow
                    height: visible ? implicitHeight : 0

                    glyph: "$"
                    name: root.runCommand
                    detail: "Run as a shell command"
                    selected: root.runRowSelected
                    onActivated: {
                        root.selectedIndex = root.results.length
                        root.activate()
                    }
                }

                // ── Empty state ──────────────────────────────────
                Item {
                    width: parent.width
                    height: visible ? 56 : 0
                    visible: root.allResults.length === 0 && !root.showRunRow

                    Text {
                        anchors.centerIn: parent
                        text: root.query === ""
                            ? "no applications found"
                            : "no match for \"" + root.query + "\""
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

                // ── Key hints ────────────────────────────────────
                Item {
                    width: parent.width
                    height: 28

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 18
                        anchors.verticalCenter: parent.verticalCenter
                        text: "↑↓ select   ↵ launch   esc close"
                        color: Material3.withAlpha(Material3.on.surfaceVariant, 0.65)
                        font.family: Material3.fontFamilyMono
                        font.pixelSize: Material3.labelSize
                        font.letterSpacing: 1.0
                    }
                }
            }
        }
    }
}
