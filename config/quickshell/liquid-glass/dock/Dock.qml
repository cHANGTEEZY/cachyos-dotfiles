import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Hyprland
import Quickshell.Services.UPower
import Qt5Compat.GraphicalEffects
import "../bar"
import "../components"
import "../services"
import "../themes"

// The editorial dock: a small glass capsule at the bottom of the screen.
//   rest  - the pinned and running apps, and the bin. Icons swell under
//           the pointer and push their neighbours apart, the one under it
//           shows its name, and an app that is starting bounces.
//   peek  - a little larger (over IPC only).
//   open  - it grows, like the Dynamic Island, into the panel (DockPanel).
//           Moving the pointer away shrinks it back.
// The window is tall enough for the open panel, but only the capsule takes
// input (`mask`), so everything around it stays clickable.
PanelWindow {
    id: dock

    property string mode: "rest"   // "rest" | "peek" | "open"

    // Every mode change goes through here: it records the capsule's size
    // *before* the mode (and so the target) changes, then springs from that
    // size to the new one. Reading the size after the change would see the
    // new target already, and the capsule would jump.
    function setMode(m) {
        if (m === mode) return
        capsule.fromW = capsule.width
        capsule.fromH = capsule.height
        capsule.morph = 0
        mode = m
        if (Material3.reduceMotion) capsule.morph = 1
        else morphAnim.restart()
    }

    anchors { bottom: true; left: true; right: true }
    implicitHeight: 760
    color: "transparent"
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: screensaver ? 0 : dock.restHeight + dock.margin + 6
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell-dock"
    WlrLayershell.keyboardFocus: dock.mode === "open" ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    mask: Region { item: capsule }

    // The spotlight launcher has borrowed this capsule (it draws it moving to
    // the centre of the screen); hide ours until it comes back.
    readonly property bool lent: !!dock.screen && ShellState.spotlightScreen === dock.screen.name
    onLentChanged: if (lent) dock.setMode("rest")

    // The screensaver is a pinned fullscreen window, which does not cover
    // layer-shell surfaces, so the dock has to step out of the way itself.
    // Hyprland's live toplevel list reports that window as a normal Alacritty,
    // so the class is read from hyprctl.
    property bool screensaver: false
    Process {
        id: coverQuery
        // The cover file is created before Alacritty opens, so the dock can
        // release its reserved strip and the screensaver can use the full monitor.
        command: ["sh", "-c", "hyprctl clients -j | python3 -c 'import json,os,sys,time\ncs=json.load(sys.stdin)\nalive=any(c.get(\"class\")==\"org.changteezy.screensaver\" and c.get(\"mapped\") is not False for c in cs)\ncover=os.environ.get(\"XDG_RUNTIME_DIR\",\"/tmp\")+\"/changteezy-screensaver/cover\"\ntry:\n    fresh=time.time()-os.path.getmtime(cover)<3\nexcept OSError:\n    fresh=False\nprint(1 if alive or fresh else 0)'"]
        stdout: StdioCollector {
            onStreamFinished: {
                const on = text.trim() === "1"
                if (dock.screensaver !== on) dock.screensaver = on
            }
        }
    }
    function refreshCover() {
        if (!coverQuery.running) coverQuery.running = true
    }
    onScreensaverChanged: if (screensaver) setMode("rest")
    Connections {
        target: Hyprland
        function onRawEvent() { dock.refreshCover() }
    }
    Timer { interval: 150; running: true; repeat: true; onTriggered: dock.refreshCover() }
    visible: !screensaver

    function publishGeometry() {
        if (!dock.screen) return
        ShellState.setDockCapsule(dock.screen.name, {
            w: capsule.width, h: capsule.height,
            restW: dock.restW, restH: dock.restHeight, margin: dock.margin
        })
    }
    onRestWChanged: publishGeometry()
    Component.onCompleted: {
        publishGeometry()
        refreshCover()
        rebuildApps()
    }

    readonly property int margin: 10
    readonly property int restHeight: 68

    // Apps that stay on the dock even when they are closed, in dock order.
    readonly property var pinIds: [
        "brave-browser", "zen", "kitty", "Alacritty",
        "org.kde.dolphin", "spotify-launcher", "cursor", "firefox"
    ]
    property var dockApps: []
    property int trashCount: 0
    readonly property string trashIconPath: trashCount > 0
        ? "/usr/share/icons/Adwaita/scalable/status/user-trash-full.svg"
        : "/usr/share/icons/Adwaita/scalable/places/user-trash.svg"

    function norm(s) {
        return (s || "").toLowerCase().replace(/\.desktop$/, "").replace(/[^a-z0-9]/g, "")
    }
    function appKeyOf(t) {
        const cls = (t.wayland && t.wayland.appId)
            || (t.lastIpcObject && (t.lastIpcObject.class || t.lastIpcObject.initialClass))
            || ""
        return norm(cls)
    }
    function entryForId(id) {
        if (!id) return null
        return DesktopEntries.byId(id)
            || DesktopEntries.byId(id + ".desktop")
            || DesktopEntries.heuristicLookup(id)
    }
    function sameApp(a, b) {
        const x = norm(a)
        const y = norm(b)
        if (!x || !y) return false
        return x === y || x.indexOf(y) >= 0 || y.indexOf(x) >= 0
    }
    function rebuildApps() {
        const tops = Hyprland.toplevels ? Hyprland.toplevels.values : []
        const running = []
        for (let i = 0; i < tops.length; i++) {
            const key = appKeyOf(tops[i])
            if (!key || key.indexOf("screensaver") >= 0) continue
            const active = tops[i].activated || (tops[i].wayland && tops[i].wayland.activated)
            let found = false
            for (let j = 0; j < running.length; j++) {
                if (running[j].key === key) {
                    if (active) running[j].focused = true
                    found = true
                    break
                }
            }
            if (!found) {
                const cls = (tops[i].wayland && tops[i].wayland.appId)
                    || (tops[i].lastIpcObject && tops[i].lastIpcObject.class) || key
                running.push({ key: key, cls: cls, focused: !!active })
            }
        }
        const items = []
        const used = {}
        for (let i = 0; i < pinIds.length; i++) {
            const entry = entryForId(pinIds[i])
            if (!entry) continue
            let run = null
            for (let j = 0; j < running.length; j++) {
                if (sameApp(running[j].key, pinIds[i]) || sameApp(running[j].key, entry.id) || sameApp(running[j].cls, entry.name)) {
                    run = running[j]
                    used[running[j].key] = true
                    break
                }
            }
            items.push({
                key: run ? run.key : norm(entry.id || pinIds[i]),
                name: entry.name || pinIds[i],
                icon: entry.icon || "",
                entryId: entry.id || pinIds[i],
                running: !!run,
                focused: !!(run && run.focused)
            })
        }
        for (let i = 0; i < running.length; i++) {
            if (used[running[i].key]) continue
            const entry = entryForId(running[i].cls)
            items.push({
                key: running[i].key,
                name: entry && entry.name ? entry.name : running[i].cls,
                icon: entry && entry.icon ? entry.icon : "",
                entryId: entry && entry.id ? entry.id : "",
                running: true,
                focused: running[i].focused
            })
        }
        // Hyprland reports every event, and most change nothing here. Leaving
        // the list alone then keeps the icons from being rebuilt.
        const signature = JSON.stringify(items)
        if (signature === _appsSignature) return
        _appsSignature = signature
        dockApps = items
    }
    property string _appsSignature: ""
    function activateApp(app) {
        const tops = Hyprland.toplevels ? Hyprland.toplevels.values : []
        let fallback = null
        for (let i = 0; i < tops.length; i++) {
            if (!sameApp(appKeyOf(tops[i]), app.key)) continue
            const active = tops[i].activated || (tops[i].wayland && tops[i].wayland.activated)
            if (!active && tops[i].wayland) {
                tops[i].wayland.activate()
                return
            }
            fallback = tops[i]
        }
        if (fallback && fallback.wayland) {
            fallback.wayland.activate()
            return
        }
        const entry = entryForId(app.entryId)
        if (!entry) return
        entry.execute()
        dock.bounce(app)
    }

    // ── Magnification ────────────────────────────────────────
    // Icons near the pointer swell and take more room, so their neighbours
    // move apart and the capsule widens. Sizes come from where each icon
    // sits at rest and from the pointer's distance to the capsule's centre,
    // which does not move as the capsule widens; the layout the swelling
    // produces never feeds back into it.
    readonly property int iconSize: 36
    readonly property int iconSlot: 52
    readonly property int iconGap: 2
    readonly property int separatorWidth: 14
    readonly property real magnifyPeak: 1.55
    // How far from the pointer an icon still swells.
    readonly property real magnifyReach: 150
    // The size icons are drawn at; they are scaled down from it.
    readonly property int iconMax: Math.ceil(iconSize * magnifyPeak)

    // The pointer's x from the capsule's centre, kept after it leaves so the
    // icons settle where they were.
    property real pointerX: 0
    readonly property bool pointerIn: dockHover.hovered && dock.mode === "rest" && !dock.lent
    property real magnify: pointerIn ? 1 : 0
    Behavior on magnify { NumberAnimation { duration: Material3.durationLong; easing.type: Easing.OutCubic } }

    // Slots are the apps in order, then the bin. Centre of slot `i` at rest,
    // from the row's centre.
    function restCentre(i) {
        const n = dockApps.length
        const rowWidth = n * (iconSlot + iconGap) + separatorWidth + iconGap + iconSlot
        const left = i * (iconSlot + iconGap) + (i === n ? separatorWidth + iconGap : 0)
        return left + iconSlot / 2 - rowWidth / 2
    }
    // How much slot `i` is magnified: 1 at rest, `magnifyPeak` under the
    // pointer, easing off along a cosine to nothing at `magnifyReach`.
    function growAt(i) {
        if (magnify <= 0) return 1
        const d = Math.abs(pointerX - restCentre(i))
        if (d >= magnifyReach) return 1
        return 1 + (magnifyPeak - 1) * magnify * 0.5 * (1 + Math.cos(Math.PI * d / magnifyReach))
    }
    // Where every slot ends up: { spans: [{ left, width }], extra }, `left`
    // from the row's centre and `extra` the width the swelling adds.
    readonly property var grown: {
        const n = dockApps.length
        const widths = []
        let extra = 0
        for (let i = 0; i <= n; i++) {
            const more = iconSize * (growAt(i) - 1)
            widths.push(iconSlot + more)
            extra += more
        }
        let x = -(n * (iconSlot + iconGap) + separatorWidth + iconGap + iconSlot + extra) / 2
        const spans = []
        for (let i = 0; i <= n; i++) {
            if (i === n) x += separatorWidth + iconGap
            spans.push({ left: x, width: widths[i] })
            x += widths[i] + iconGap
        }
        return { spans: spans, extra: extra }
    }
    // The slot under the pointer, or -1.
    readonly property int hoveredSlot: {
        if (!pointerIn) return -1
        const spans = grown.spans
        for (let i = 0; i < spans.length; i++) {
            if (pointerX >= spans[i].left - iconGap / 2 && pointerX < spans[i].left + spans[i].width + iconGap / 2) return i
        }
        return -1
    }
    readonly property string hoveredName: hoveredSlot < 0 ? ""
        : hoveredSlot >= dockApps.length ? "Trash"
        : dockApps[hoveredSlot].name
    // What the name label shows and where; both outlast the hover so the
    // label can fade out in place.
    property string labelText: ""
    property real labelCentre: 0
    function _placeLabel() {
        if (hoveredSlot < 0 || hoveredSlot >= grown.spans.length) return
        const span = grown.spans[hoveredSlot]
        labelText = hoveredName
        labelCentre = span.left + span.width / 2
    }
    onHoveredSlotChanged: _placeLabel()
    onGrownChanged: _placeLabel()

    // ── Launch bounce ────────────────────────────────────────
    // An app started from the dock hops until its window is up, three times
    // at most. Kept here, by desktop entry, because the icons are rebuilt
    // when the app list changes, which is exactly what a launch does.
    property string bounceId: ""
    property real bounceLift: 0
    property int _hops: 0
    function entryRunning(id) {
        for (let i = 0; i < dockApps.length; i++) {
            if (dockApps[i].entryId === id && dockApps[i].running) return true
        }
        return false
    }
    function bounce(app) {
        if (Material3.reduceMotion || !app.entryId) return
        bounceId = app.entryId
        _hops = 0
        hop.restart()
    }
    SequentialAnimation {
        id: hop
        NumberAnimation { target: dock; property: "bounceLift"; to: 14; duration: 170; easing.type: Easing.OutQuad }
        NumberAnimation { target: dock; property: "bounceLift"; to: 0; duration: 190; easing.type: Easing.InQuad }
        onFinished: {
            dock._hops += 1
            if (dock._hops < 3 && !dock.entryRunning(dock.bounceId)) hop.restart()
            else dock.bounceId = ""
        }
    }
    Timer {
        id: appRefresh
        interval: 80
        onTriggered: dock.rebuildApps()
    }
    Timer {
        interval: 5000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!trashProbe.running) trashProbe.running = true
    }
    Process {
        id: trashProbe
        command: ["bash", "-c", "find \"$HOME/.local/share/Trash/files\" -mindepth 1 -maxdepth 1 2>/dev/null | wc -l"]
        stdout: StdioCollector {
            onStreamFinished: dock.trashCount = parseInt(text.trim(), 10) || 0
        }
    }
    Connections {
        target: Hyprland
        function onRawEvent() { appRefresh.restart() }
        function onActiveToplevelChanged() { appRefresh.restart() }
    }
    readonly property real screenW: dock.screen ? dock.screen.width : 1920

    // Target size for each mode; the capsule springs between them.
    // Peek grows a little in both directions; the stats then slide through
    // the marquee rather than the capsule stretching to fit them all. The
    // rest width is fixed from the rest content alone, so it doesn't creep
    // while the marquee collapses. Magnified icons widen the capsule, but not
    // `restW`, which the spotlight launcher takes as the capsule's size.
    readonly property real restW: restRow.restWidth + 36
    readonly property real targetW: mode === "open" ? Math.min(780, screenW * 0.56)
                                  : mode === "peek" ? Math.min(restW + 240, 520)
                                  : restW + grown.extra
    readonly property real targetH: mode === "open" ? panel.implicitHeight
                                  : mode === "peek" ? restHeight + 10 : restHeight

    // Leaving closes after a short grace, so brushing past the edge, or the
    // panel resizing under the pointer, doesn't snap it shut.
    Timer { id: leave; interval: 320; onTriggered: dock.setMode("rest") }

    IpcHandler {
        target: "dock-" + (dock.screen ? dock.screen.name : "")
        function toggle(): void { dock.setMode(dock.mode === "open" ? "rest" : "open") }
        function peek(): void { dock.setMode("peek") }
        function rest(): void { dock.setMode("rest") }
    }

    // Soft shadow under the capsule, a little below it, so the drop sits
    // above the screen rather than on it.
    // Only underneath: narrower and lower than the capsule, so it never
    // shows above or beside it as a second, larger outline.
    RectangularGlow {
        x: capsule.x + capsule.width * 0.08
        y: capsule.y + capsule.height * 0.45
        width: capsule.width * 0.84
        height: capsule.height * 0.5
        cornerRadius: height / 2
        glowRadius: 12
        spread: 0
        color: Qt.rgba(0, 0, 0, Material3.darkMode ? 0.45 : 0.18)
        visible: Material3.chromeEdges && !dock.lent
    }

    ClippingRectangle {
        id: capsule
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: dock.margin
        // Width and height move together: both are interpolated from one
        // spring-driven progress value, so neither dimension can finish
        // before the other.
        property real fromW: dock.targetW
        property real fromH: dock.targetH
        property real morph: 1
        width: fromW + (dock.targetW - fromW) * morph
        height: fromH + (dock.targetH - fromH) * morph
        radius: dock.mode === "open" ? 28 : height / 2
        opacity: dock.lent ? 0 : 1
        onWidthChanged: dock.publishGeometry()
        onHeightChanged: dock.publishGeometry()

        SpringAnimation {
            id: morphAnim
            target: capsule
            property: "morph"
            to: 1
            // Opening overshoots a touch, like the Dynamic Island; closing
            // and peeking are calmer.
            spring: dock.mode === "open" ? 6.2 : 7.2
            damping: dock.mode === "open" ? 0.62 : 0.75
            epsilon: 0.002
        }
        // Glass: Hyprland blurs what's behind (layer rule "quickshell-dock").
        // The open panel is a little denser so its tiles read over busy
        // windows; the capsule stays lighter.
        // Light mode is white frosted glass rather than a grey tint.
        color: Material3.darkMode
            ? Material3.withAlpha(Material3.surfaceContainer, dock.mode === "open" ? 0.62 : 0.72)
            : Qt.rgba(0.11, 0.11, 0.13, dock.mode === "open" ? 0.78 : 0.82)
        Behavior on color { ColorAnimation { duration: Material3.durationMedium } }

        Behavior on radius { NumberAnimation { duration: Material3.durationMedium; easing.type: Easing.OutCubic } }

        HoverHandler {
            id: hover
            onHoveredChanged: {
                if (hovered) leave.stop()
                else leave.restart()
            }
        }

        // Real refraction (components/Refraction.qml). At rest and peek only
        // the wallpaper is behind the capsule, so it bends that; the open
        // panel can sit over windows, so it bends a live capture at its rim.
        Refraction {
            target: capsule
            screen: dock.screen
            source: dock.mode === "open" ? "screen" : "wallpaper"
            windowY: (dock.screen ? dock.screen.height : 1080) - dock.height
            radius: capsule.radius
            strength: Material3.darkMode ? 1 : 0.6
        }

        // Droplet lighting (dock/droplet.frag): highlight, dark lens rim,
        // bottom caustic. Lighter touch on the big open panel and in light
        // mode, where it would otherwise grey the white glass.
        ShaderEffect {
            anchors.fill: parent
            fragmentShader: Qt.resolvedUrl("droplet.frag.qsb")
            property vector2d itemSize: Qt.vector2d(width, height)
            property real radius: capsule.radius
            // One light for the whole drop: the chrome edge's.
            property real angle: capEdge.angle
            property real strength: (capEdge.hovered || dock.pointerIn ? 1.0 : 0.6)
                                    * (dock.mode === "open" ? 0.6 : 1.0)
                                    * (Material3.darkMode ? 1.0 : 0.6)
            Behavior on strength { NumberAnimation { duration: Material3.durationLong; easing.type: Easing.OutCubic } }
        }

        // ── Panel (open) ─────────────────────────────────────────
        DockPanel {
            id: panel
            screen: dock.screen
            shown: dock.mode === "open"
            // Fixed to the open width and pinned to the bottom, so the
            // capsule reveals it as it grows instead of reflowing it.
            width: Math.min(780, dock.screenW * 0.56)
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            height: implicitHeight
            opacity: dock.mode === "open" ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: dock.mode === "open" ? 300 : 120; easing.type: Easing.OutCubic } }
        }

        ChromeEdge {
            id: capEdge
            radius: capsule.radius
            restIntensity: 0.35
            hoverIntensity: 0.7
            bandScale: dock.mode === "open" ? 1 : 0.6
        }
    }

    // ── Capsule face (rest and peek) ─────────────────────────
    // Over the capsule rather than inside it: the capsule clips, and an icon
    // that is magnified or bouncing rises past its top edge.
    Item {
        id: face
        anchors.fill: capsule
        opacity: dock.mode === "open" || dock.lent ? 0 : 1
        visible: opacity > 0 && !dock.lent
        Behavior on opacity { NumberAnimation { duration: dock.mode === "open" ? 120 : 260 } }

        HoverHandler {
            id: dockHover
            onPointChanged: if (hovered) dock.pointerX = point.scenePosition.x - (capsule.x + capsule.width / 2)
        }

        Row {
            id: restRow
            anchors.centerIn: parent
            spacing: dock.iconGap

            Repeater {
                model: dock.dockApps
                delegate: Item {
                    id: appIcon
                    required property var modelData
                    required property int index
                    readonly property real grow: dock.growAt(index)
                    readonly property bool bouncing: modelData.entryId !== "" && modelData.entryId === dock.bounceId
                    width: dock.iconSlot + dock.iconSize * (grow - 1)
                    height: 58

                    // Drawn at the largest size it reaches and scaled down
                    // from there, so growing neither reloads nor blurs it.
                    Item {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 12 + (appIcon.bouncing ? dock.bounceLift : 0)
                        width: dock.iconMax
                        height: dock.iconMax
                        transformOrigin: Item.Bottom
                        scale: dock.iconSize / dock.iconMax * appIcon.grow

                        IconImage {
                            anchors.fill: parent
                            visible: modelData.icon !== ""
                            source: modelData.icon !== "" ? Quickshell.iconPath(modelData.icon, true) : ""
                            asynchronous: true
                            mipmap: true
                        }
                        Text {
                            anchors.centerIn: parent
                            visible: modelData.icon === ""
                            text: (modelData.name || "?").charAt(0).toUpperCase()
                            color: Material3.on.surface
                            font.family: Material3.fontFamily
                            font.pixelSize: 25
                            font.weight: Font.Medium
                        }
                    }

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 4
                        width: modelData.focused ? 12 : 4
                        height: 4
                        radius: 2
                        visible: modelData.running
                        color: Material3.on.surface
                        opacity: modelData.focused ? 0.9 : 0.45
                    }

                    TapHandler { onTapped: dock.activateApp(modelData) }
                }
            }

            Item {
                width: dock.separatorWidth
                height: 58
                Rectangle {
                    anchors.centerIn: parent
                    width: 1
                    height: 28
                    color: Material3.outlineVariant
                }
            }

            Item {
                id: trashIcon
                readonly property real grow: dock.growAt(dock.dockApps.length)
                width: dock.iconSlot + dock.iconSize * (grow - 1)
                height: 58

                IconImage {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 12
                    width: dock.iconMax
                    height: dock.iconMax
                    transformOrigin: Item.Bottom
                    scale: dock.iconSize / dock.iconMax * trashIcon.grow
                    source: "file://" + dock.trashIconPath
                    asynchronous: true
                    mipmap: true
                }
                TapHandler {
                    onTapped: Quickshell.execDetached(["dolphin", "trash:/"])
                }
            }

            // Count the bin in by hand. implicitWidth was settling short, so the
            // capsule clipped the last slot and nothing could sit at the end.
            readonly property real restWidth: dock.dockApps.length * 54 + 14 + 56 + 32
        }
    }

    // The name of the icon under the pointer, in a small glass pill above it.
    Rectangle {
        id: nameLabel
        readonly property bool shown: dock.hoveredName !== "" && dock.bounceId === ""
        x: Math.max(8, Math.min(dock.width - width - 8,
            capsule.x + capsule.width / 2 + dock.labelCentre - width / 2))
        y: capsule.y - height - 14
        width: nameText.implicitWidth + 26
        height: 28
        radius: height / 2
        color: Material3.glassTint
        border.width: 1
        border.color: Material3.glassBorder
        opacity: shown ? 1 : 0
        // Gone at once when the launcher takes the capsule away.
        visible: opacity > 0.01 && !dock.lent
        Behavior on opacity { NumberAnimation { duration: Material3.durationMedium } }

        // No refraction: that would capture the screen for as long as the
        // pointer rests on the dock. The blur behind is Hyprland's.
        Glass { screen: dock.screen; strength: 0; light: 0.5 }

        Text {
            id: nameText
            anchors.centerIn: parent
            text: dock.labelText
            color: "#f5f5f7"
            font.family: Material3.fontFamily
            font.pixelSize: 12
            font.weight: Font.Medium
        }
    }

    SystemClock { id: clock; precision: SystemClock.Minutes }

    // An icon in the capsule that lights up under the pointer: a soft round
    // highlight, full-strength colour, a slight lift, and its own chrome rim
    // whose light follows the pointer across it. Its handlers only observe,
    // so the capsule's own hover and click still apply.
    component CapsuleIcon: Item {
        id: ci
        property string iconName
        width: 28
        height: 28
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: Material3.on.surface
            opacity: iconHover.hovered ? 0.12 : 0
            Behavior on opacity { NumberAnimation { duration: Material3.durationShort } }
        }
        ChromeEdge {
            radius: width / 2
            restIntensity: 0
            hoverIntensity: 0.9
            bandScale: 0.45
        }
        Icon {
            anchors.centerIn: parent
            name: ci.iconName
            size: 17
            color: iconHover.hovered ? Material3.on.surface : Material3.on.surfaceVariant
            scale: iconHover.hovered ? 1.12 : 1
            Behavior on scale { SpringAnimation { spring: 7.5; damping: 0.7 } }
        }
        HoverHandler { id: iconHover; blocking: false }
    }

    component MarqueeItem: Row {
        property string label
        property string value
        spacing: 6
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: parent.label
            color: Material3.on.surfaceVariant
            font.family: Material3.fontFamilyMono
            font.pixelSize: Material3.labelSize - 1
            font.letterSpacing: 1.4
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: parent.value
            color: Material3.on.surface
            font.family: Material3.fontFamilyMono
            font.pixelSize: Material3.labelSize
        }
    }
}
