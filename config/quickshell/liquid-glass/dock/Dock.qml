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
//   rest  - workspaces, time and status.
//   peek  - on hover it widens, and CPU, memory, network speed and the
//           window title slide through it as a marquee.
//   open  - on click it grows, like the Dynamic Island, into the panel
//           (DockPanel). Moving the pointer away shrinks it back.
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
        dockApps = items
    }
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
        if (entry) entry.execute()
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
    // while the marquee collapses.
    readonly property real restW: restRow.restWidth + 36
    readonly property real targetW: mode === "open" ? Math.min(780, screenW * 0.56)
                                  : mode === "peek" ? Math.min(restW + 240, 520)
                                  : restW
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
            property real strength: (capEdge.hovered ? 1.0 : 0.6)
                                    * (dock.mode === "open" ? 0.6 : 1.0)
                                    * (Material3.darkMode ? 1.0 : 0.6)
            Behavior on strength { NumberAnimation { duration: Material3.durationLong; easing.type: Easing.OutCubic } }
        }

        // ── Capsule face (rest and peek) ─────────────────────────
        Item {
            id: face
            anchors.fill: parent
            opacity: dock.mode === "open" || dock.lent ? 0 : 1
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: dock.mode === "open" ? 120 : 260 } }

            Row {
                id: restRow
                anchors.centerIn: parent
                spacing: 2
                readonly property real pointerX: dockHover.hovered ? dockHover.point.position.x : -999

                HoverHandler { id: dockHover }

                Repeater {
                    model: dock.dockApps
                    delegate: Item {
                        id: appIcon
                        required property var modelData
                        width: 52
                        height: 58
                        readonly property real grow: {
                            const dist = Math.abs(restRow.pointerX - (appIcon.x + appIcon.width / 2))
                            if (restRow.pointerX < 0) return 1
                            return Math.max(1, 1.38 - dist / 170)
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            width: 40
                            height: 40
                            radius: 10
                            color: Material3.on.surface
                            opacity: iconHover.hovered ? 0.08 : 0
                        }

                        Item {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 12
                            width: 36
                            height: 36
                            transform: Scale {
                                origin.x: 18
                                origin.y: 36
                                xScale: appIcon.grow
                                yScale: appIcon.grow
                            }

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
                                font.pixelSize: 16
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

                        HoverHandler { id: iconHover }
                        TapHandler { onTapped: dock.activateApp(modelData) }
                    }
                }

                Item {
                    width: 14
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
                    width: 52
                    height: 58
                    readonly property real grow: {
                        const dist = Math.abs(restRow.pointerX - (trashIcon.x + trashIcon.width / 2))
                        if (restRow.pointerX < 0) return 1
                        return Math.max(1, 1.38 - dist / 170)
                    }
                    IconImage {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 12
                        width: 36 * trashIcon.grow
                        height: width
                        source: "file://" + dock.trashIconPath
                        asynchronous: true
                        mipmap: true
                    }
                    HoverHandler { id: trashHover }
                    TapHandler {
                        onTapped: Quickshell.execDetached(["dolphin", "trash:/"])
                    }
                }

                // Count the bin in by hand. implicitWidth was settling short, so the
                // capsule clipped the last slot and nothing could sit at the end.
                readonly property real restWidth: dock.dockApps.length * 54 + 14 + 56 + 32
            }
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
