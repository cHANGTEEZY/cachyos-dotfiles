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
    }

    readonly property int margin: 14
    readonly property int restHeight: 48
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
            ? Material3.withAlpha(Material3.surfaceContainer, dock.mode === "open" ? 0.5 : 0.5)
            : Qt.rgba(1, 1, 1, dock.mode === "open" ? 0.62 : 0.6)
        Behavior on color { ColorAnimation { duration: Material3.durationMedium } }

        Behavior on radius { NumberAnimation { duration: Material3.durationMedium; easing.type: Easing.OutCubic } }

        HoverHandler {
            id: hover
            onHoveredChanged: {
                if (hovered) {
                    leave.stop()
                    if (dock.mode === "rest") dock.setMode("peek")
                } else {
                    leave.restart()
                }
            }
        }
        TapHandler {
            enabled: dock.mode !== "open"
            onTapped: dock.setMode("open")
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
                // Gaps are explicit spacers rather than `spacing`, so the
                // marquee's slot carries its own trailing gap and can shrink
                // continuously to nothing: with `spacing`, a zero-width item
                // still owns a gap, and dropping it snapped the width by 16px.
                spacing: 0

                Workspaces {
                    id: wsCell
                    anchors.verticalCenter: parent.verticalCenter
                    screen: dock.screen
                }
                Item { width: 16; height: 1 }

                // Peek: the marquee opens up between workspaces and time. Its
                // slot is exactly the room the capsule has beyond its rest
                // width, so the content follows the capsule frame by frame on
                // the capsule's own spring, with nothing of its own to settle.
                Item {
                    id: slot
                    anchors.verticalCenter: parent.verticalCenter
                    width: dock.mode === "open" ? 0 : Math.max(0, capsule.width - dock.restW)
                    height: marquee.implicitHeight
                    clip: true

                Marquee {
                    id: marquee
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(0, slot.width - 16)
                    opacity: dock.mode === "peek" ? 1 : 0
                    running: dock.mode === "peek"
                    Behavior on opacity { NumberAnimation { duration: Material3.durationMedium } }

                    MarqueeItem { label: "CPU"; value: SystemStats.cpuLabel }
                    MarqueeItem { label: "RAM"; value: SystemStats.memLabel }
                    MarqueeItem { label: "↓"; value: SystemStats.rxLabel }
                    MarqueeItem { label: "↑"; value: SystemStats.txLabel }
                    WindowTitle { screen: dock.screen; maxWidth: 260; visible: hasTitle }
                }
                }

                Text {
                    id: timeCell
                    anchors.verticalCenter: parent.verticalCenter
                    rightPadding: 16
                    text: Qt.formatTime(clock.date, "HH:mm")
                    color: Material3.on.surface
                    font.family: Material3.fontFamilyMono
                    font.pixelSize: Material3.titleSize
                    font.weight: Font.Medium
                }

                Row {
                    id: statusCell
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    CapsuleIcon { iconName: "wifi" }
                    CapsuleIcon { iconName: AudioService.volumeIcon }
                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2
                        visible: UPower.displayDevice && UPower.displayDevice.isPresent
                        CapsuleIcon { iconName: "battery_android_full" }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: UPower.displayDevice ? Math.round(UPower.displayDevice.percentage * 100) + "%" : ""
                            color: Material3.on.surface
                            font.family: Material3.fontFamilyMono
                            font.pixelSize: Material3.labelSize
                        }
                    }
                }

                // Width of everything except the marquee, for sizing it.
                // The fixed parts only (never the slot, which is sized from
                // this), so there is no binding loop.
                readonly property real restWidth: wsCell.implicitWidth + 16 + timeCell.implicitWidth + statusCell.implicitWidth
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
