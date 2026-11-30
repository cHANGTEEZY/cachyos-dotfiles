import QtQuick
import Quickshell
import Quickshell.Widgets
import Qt5Compat.GraphicalEffects
import "../components"
import "../services"
import "../themes"

// Editorial launcher. It is the dock capsule, borrowed: on open the dock
// hides its capsule and this glass shape starts exactly where the capsule
// was, then springs up to the centre of the screen and opens into the search
// panel. Closing runs the same motion back down and hands the capsule back.
//
// Search, ranking and launching live in Launcher.qml (`launcher`); this file
// is only the look and the motion.
Item {
    id: spot

    required property var launcher
    anchors.fill: parent

    // 0 = on the dock capsule, 1 = open in the centre. One spring drives
    // position, width and height together.
    property real morph: 0
    readonly property real p: Math.max(0, morph)
    // Still on screen: open, or on its way back to the dock.
    readonly property bool active: launcher.opened || morphAnim.running || closeAnim.running

    // The dock capsule the motion starts from / returns to.
    property string screenName: ""
    property real fromW: 280
    property real fromH: 48
    property real dockMargin: 14

    readonly property real openW: Math.min(640, width - 64)
    // Panel height follows the result count on its own spring.
    property real openH: Math.min(content.implicitHeight, height * 0.7)
    Behavior on openH {
        enabled: spot.p > 0.98
        SpringAnimation { spring: 6.5; damping: 0.7; epsilon: 0.3 }
    }
    readonly property real openY: Math.round(height * 0.2)
    readonly property real fromY: height - dockMargin - fromH

    function _dockGeo(rest) {
        const g = ShellState.dockCapsules[screenName]
        if (!g) return
        fromW = rest ? g.restW : g.w
        fromH = rest ? g.restH : g.h
        dockMargin = g.margin
    }

    function openFrom(name) {
        screenName = name
        _dockGeo(false)
        ShellState.spotlightScreen = name
        closeAnim.stop()
        if (Material3.reduceMotion) morph = 1
        else morphAnim.restart()
        input.text = ""
        list.positionViewAtBeginning()
        input.forceActiveFocus()
    }

    function closeToDock() {
        _dockGeo(true)              // the dock will be at rest when it returns
        morphAnim.stop()
        if (Material3.reduceMotion) { morph = 0; _landed() }
        else closeAnim.restart()
    }

    function _landed() {
        if (!launcher.opened && ShellState.spotlightScreen === screenName)
            ShellState.spotlightScreen = ""
    }

    function ensureVisible(i) {
        list.positionViewAtIndex(Math.min(i, list.count - 1), ListView.Contain)
    }

    // Opening springs with a little overshoot, like a drop landing.
    SpringAnimation {
        id: morphAnim
        target: spot
        property: "morph"
        to: 1
        spring: 3.0
        damping: 0.3
        epsilon: 0.002
    }
    // Closing eases into the dock on a fixed time, so the capsule is handed
    // back promptly instead of waiting out a spring's long tail.
    NumberAnimation {
        id: closeAnim
        target: spot
        property: "morph"
        to: 0
        duration: 360
        easing.type: Easing.OutCubic
        onFinished: spot._landed()
    }

    // Dim the desktop a little, so the panel reads; clicking it closes.
    // Kept under the layer rule's ignore_alpha (0.2) so Hyprland doesn't blur
    // the whole screen behind it: the desktop stays sharp, only the panel
    // is frosted.
    Rectangle {
        anchors.fill: parent
        color: Material3.darkMode ? Qt.rgba(0, 0, 0, 0.15) : Qt.rgba(0, 0, 0, 0.08)
        opacity: Math.min(1, spot.p)
        MouseArea {
            anchors.fill: parent
            enabled: spot.launcher.opened
            onClicked: spot.launcher.close()
        }
    }

    Item {
        id: body
        width: spot.fromW + (spot.openW - spot.fromW) * spot.p
        height: spot.fromH + (spot.openH - spot.fromH) * spot.p
        x: Math.round((spot.width - width) / 2)
        y: spot.fromY + (spot.openY - spot.fromY) * spot.p

        // A diffuse shadow under the panel. The core sits well inside the
        // panel (30 px up from its edge) and the blur is wide, so what shows
        // below is a fade with no visible boundary.
        RectangularGlow {
            readonly property real blur: 18 + 26 * spot.p
            x: parent.width * 0.14
            width: parent.width * 0.72
            y: parent.height * 0.55
            height: Math.max(1, parent.height * 0.45 - 30 * spot.p)
            glowRadius: blur
            cornerRadius: blur
            spread: 0
            color: Qt.rgba(0, 0, 0, Material3.darkMode ? 0.32 : 0.12)
        }

        ClippingRectangle {
            id: shape
            anchors.fill: parent
            radius: Math.min(height / 2, 26)
            // From the capsule's light glass to the denser panel glass.
            color: Material3.darkMode
                ? Material3.withAlpha(Material3.surfaceContainer, 0.5 + 0.3 * Math.min(1, spot.p))
                : Qt.rgba(1, 1, 1, 0.6 + 0.26 * Math.min(1, spot.p))

            // The rim bends what's around the panel (a live capture, only
            // while the launcher is on screen).
            Refraction {
                target: shape
                screen: spot.launcher.screen
                source: "screen"
                radius: shape.radius
                follow: Qt.point(body.x, body.y)
                strength: Math.min(1, spot.p) * (Material3.darkMode ? 1 : 0.6)
            }

            ShaderEffect {
                anchors.fill: parent
                fragmentShader: Qt.resolvedUrl("../dock/droplet.frag.qsb")
                property vector2d itemSize: Qt.vector2d(width, height)
                property real radius: shape.radius
                property real angle: edge.angle
                property real strength: (1.0 - 0.4 * Math.min(1, spot.p))
                                        * (Material3.darkMode ? 1.0 : 0.6)
            }

            Column {
                id: content
                width: spot.openW
                anchors.horizontalCenter: parent.horizontalCenter
                // Content waits until the shape is mostly open, so it never
                // squeezes through the capsule.
                opacity: Math.max(0, Math.min(1, (spot.p - 0.55) / 0.4))
                visible: opacity > 0

                // ── Search field ─────────────────────────
                Item {
                    width: parent.width
                    height: 62

                    Icon {
                        id: searchIcon
                        name: "search"
                        size: 18
                        color: Material3.on.surfaceVariant
                        anchors.left: parent.left
                        anchors.leftMargin: 24
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    TextInput {
                        id: input
                        anchors.left: searchIcon.right
                        anchors.leftMargin: 14
                        anchors.right: count.left
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        color: Material3.on.surface
                        font.family: Material3.fontFamily
                        font.pixelSize: 19
                        font.weight: Font.Light
                        selectionColor: Material3.withAlpha(Material3.on.surface, 0.2)
                        selectedTextColor: Material3.on.surface
                        clip: true

                        cursorDelegate: Rectangle {
                            width: 2
                            radius: 1
                            color: Material3.on.surface
                            visible: input.activeFocus
                            SequentialAnimation on opacity {
                                running: input.activeFocus
                                loops: Animation.Infinite
                                NumberAnimation { to: 0.2; duration: 560; easing.type: Easing.InOutSine }
                                NumberAnimation { to: 1.0; duration: 560; easing.type: Easing.InOutSine }
                            }
                        }

                        onTextChanged: {
                            spot.launcher.query = text
                            spot.launcher.selectedIndex = 0
                            list.positionViewAtBeginning()
                        }
                        Keys.onDownPressed: spot.launcher.step(1)
                        Keys.onUpPressed: spot.launcher.step(-1)
                        Keys.onTabPressed: spot.launcher.step(1)
                        Keys.onBacktabPressed: spot.launcher.step(-1)
                        Keys.onEscapePressed: spot.launcher.close()
                        Keys.onReturnPressed: spot.launcher.activate()
                        Keys.onEnterPressed: spot.launcher.activate()

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: input.text === ""
                            text: "Search apps, or type > to run a command"
                            color: Material3.withAlpha(Material3.on.surfaceVariant, 0.7)
                            font.family: Material3.fontFamily
                            font.pixelSize: 17
                            font.weight: Font.Light
                        }
                    }

                    Text {
                        id: count
                        anchors.right: parent.right
                        anchors.rightMargin: 24
                        anchors.verticalCenter: parent.verticalCenter
                        text: spot.launcher.runMode ? "command"
                            : spot.launcher.allResults.length + (spot.launcher.allResults.length === 1 ? " app" : " apps")
                        color: Material3.withAlpha(Material3.on.surfaceVariant, 0.75)
                        font.family: Material3.fontFamily
                        font.pixelSize: 12
                    }
                }

                Rectangle {
                    width: parent.width - 40
                    anchors.horizontalCenter: parent.horizontalCenter
                    height: 1
                    color: Material3.withAlpha(Material3.on.surface, 0.08)
                }

                Item { width: 1; height: 6 }

                // ── Results ─────────────────────────────
                ListView {
                    id: list
                    width: parent.width
                    height: Math.min(6 * 50, contentHeight)
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: spot.launcher.results

                    LiquidSpan {
                        id: hlSpan
                        from: spot.launcher.selectedIndex * 50
                        to: from + 50
                    }
                    Rectangle {
                        parent: list.contentItem
                        visible: !spot.launcher.runRowSelected && spot.launcher.results.length > 0
                        x: 8
                        width: list.width - 16
                        y: hlSpan.a
                        height: hlSpan.b - hlSpan.a
                        radius: 14
                        color: Material3.withAlpha(Material3.on.surface, Material3.darkMode ? 0.07 : 0.06)
                        border.width: 1
                        border.color: Material3.withAlpha(Material3.on.surface, 0.07)
                        ChromeEdge {
                            radius: parent.radius
                            restIntensity: 0.35
                            hoverIntensity: 0.6
                            bandScale: 0.5
                        }
                    }

                    delegate: SpotlightRow {
                        required property var modelData
                        required property int index
                        width: list.width
                        name: modelData.name || ""
                        detail: modelData.genericName || modelData.comment || ""
                        iconSource: modelData.icon ? Quickshell.iconPath(modelData.icon, true) : ""
                        selected: !spot.launcher.runRowSelected && spot.launcher.selectedIndex === index
                        onActivated: {
                            spot.launcher.selectedIndex = index
                            spot.launcher.activate()
                        }
                    }
                }

                SpotlightRow {
                    width: parent.width
                    visible: spot.launcher.showRunRow
                    height: visible ? implicitHeight : 0
                    glyph: "$"
                    name: spot.launcher.runCommand
                    detail: "Run as a shell command"
                    selected: spot.launcher.runRowSelected
                    onActivated: {
                        spot.launcher.selectedIndex = spot.launcher.results.length
                        spot.launcher.activate()
                    }
                    Rectangle {
                        z: -1
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        radius: 14
                        visible: parent.selected
                        color: Material3.withAlpha(Material3.on.surface, Material3.darkMode ? 0.07 : 0.06)
                        border.width: 1
                        border.color: Material3.withAlpha(Material3.on.surface, 0.07)
                    }
                }

                Item {
                    width: parent.width
                    height: visible ? 56 : 0
                    visible: spot.launcher.allResults.length === 0 && !spot.launcher.showRunRow
                    Text {
                        anchors.centerIn: parent
                        text: spot.launcher.query === "" ? "No applications found"
                            : "Nothing matches “" + spot.launcher.query + "”"
                        color: Material3.on.surfaceVariant
                        font.family: Material3.fontFamily
                        font.pixelSize: 13
                    }
                }

                // ── Footer hints ────────────────────────
                Item {
                    width: parent.width
                    height: 40
                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: 24
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 18
                        Repeater {
                            model: [["↑↓", "select"], ["↵", "open"], [">", "command"], ["esc", "close"]]
                            Row {
                                required property var modelData
                                spacing: 6
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: keyText.implicitWidth + 10
                                    height: 18
                                    radius: 6
                                    color: Material3.withAlpha(Material3.on.surface, 0.06)
                                    border.width: 1
                                    border.color: Material3.withAlpha(Material3.on.surface, 0.08)
                                    Text {
                                        id: keyText
                                        anchors.centerIn: parent
                                        text: modelData[0]
                                        color: Material3.on.surfaceVariant
                                        font.family: Material3.fontFamily
                                        font.pixelSize: 11
                                    }
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData[1]
                                    color: Material3.withAlpha(Material3.on.surfaceVariant, 0.75)
                                    font.family: Material3.fontFamily
                                    font.pixelSize: 12
                                }
                            }
                        }
                    }
                }
            }

            ChromeEdge {
                id: edge
                radius: shape.radius
                restIntensity: 0.35
                hoverIntensity: 0.7
                bandScale: 0.6 + 0.4 * Math.min(1, spot.p)
            }
        }
    }
}
