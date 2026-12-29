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
// What is listed, and what Return, Delete and the other keys do, lives in
// Launcher.qml (`launcher`); this file is only the look and the motion. The
// two chips beside the search field switch between its modes.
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
    // Panel height follows the row count on its own spring.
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

    // Rows differ in height: an image has a thumbnail, copied text has two
    // lines. `offsets` is the top of every row plus the bottom of the last,
    // which is where the highlight goes.
    function rowHeight(r) { return r.tall ? 76 : r.wrap ? 56 : 50 }
    readonly property var offsets: {
        const out = [0]
        let y = 0
        const rows = launcher.rows
        for (let i = 0; i < rows.length; i++) {
            y += spot.rowHeight(rows[i])
            out.push(y)
        }
        return out
    }

    Connections {
        target: spot.launcher
        enabled: spot.launcher.editorial
        function onInputReset() {
            input.text = ""
            list.positionViewAtBeginning()
            input.forceActiveFocus()
        }
        function onSelectedIndexChanged() {
            list.positionViewAtIndex(spot.launcher.selectedIndex, ListView.Contain)
        }
        // A new list starts at the top again; put the selection back in
        // view, which matters after deleting a row far down the list.
        function onRowsChanged() {
            Qt.callLater(() => list.positionViewAtIndex(spot.launcher.selectedIndex, ListView.Contain))
        }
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
        // below is a fade with no visible boundary. Drawn here rather than
        // by Glass because the shape clips its children.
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
                : Material3.withAlpha(Material3.surface, 0.66 + 0.22 * Math.min(1, spot.p))

            // Clicks on the panel's own blank areas (the footer, the gaps
            // between rows) stop here instead of reaching the scrim behind
            // and closing the panel.
            MouseArea { anchors.fill: parent }

            // The rim bends what's around the panel, and the droplet light
            // eases off as the capsule grows into the big panel.
            Glass {
                target: shape
                screen: spot.launcher.screen
                shadow: false
                follow: Qt.point(body.x, body.y)
                strength: Math.min(1, spot.p)
                light: 1.0 - 0.4 * Math.min(1, spot.p)
                angle: edge.angle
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

                        // Typing always restarts the selection at the top:
                        // the old position means nothing in a new list.
                        onTextChanged: {
                            spot.launcher.query = text
                            spot.launcher.selectedIndex = 0
                            list.positionViewAtBeginning()
                        }
                        Keys.onPressed: (event) => spot.launcher.handleKey(event, input)

                        Text {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            visible: input.text === ""
                            text: spot.launcher.placeholder
                            elide: Text.ElideRight
                            color: Material3.withAlpha(Material3.on.surfaceVariant, 0.7)
                            font.family: Material3.fontFamily
                            font.pixelSize: 17
                            font.weight: Font.Light
                        }
                    }

                    Text {
                        id: count
                        anchors.right: modes.left
                        anchors.rightMargin: 14
                        anchors.verticalCenter: parent.verticalCenter
                        text: spot.launcher.countText
                        color: Material3.withAlpha(Material3.on.surfaceVariant, 0.75)
                        font.family: Material3.fontFamily
                        font.pixelSize: 12
                    }

                    // ── Mode chips ───────────────────────
                    // Apps and Clipboard. One round highlight slides between
                    // them, so the switch reads as the same control moving.
                    Rectangle {
                        id: modes
                        anchors.right: parent.right
                        anchors.rightMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        width: 2 * 32 + 6
                        height: 36
                        radius: 18
                        color: Material3.withAlpha(Material3.on.surface, 0.05)
                        border.width: 1
                        border.color: Material3.withAlpha(Material3.on.surface, 0.07)

                        LiquidSpan {
                            id: chipSpan
                            from: 3 + (spot.launcher.clipMode ? 32 : 0)
                            to: from + 32
                        }
                        Rectangle {
                            x: chipSpan.a
                            width: chipSpan.b - chipSpan.a
                            y: 3
                            height: 30
                            radius: 15
                            color: Material3.withAlpha(Material3.on.surface, Material3.darkMode ? 0.14 : 0.1)
                            border.width: 1
                            border.color: Material3.withAlpha(Material3.on.surface, 0.1)
                        }

                        Repeater {
                            model: [["apps", "apps"], ["clipboard", "content_paste"]]

                            Item {
                                id: chip
                                required property var modelData
                                required property int index
                                readonly property bool current: spot.launcher.mode === modelData[0]

                                x: 3 + index * 32
                                y: 3
                                width: 32
                                height: 30

                                Icon {
                                    anchors.centerIn: parent
                                    name: chip.modelData[1]
                                    size: 15
                                    color: chip.current || chipHover.hovered
                                        ? Material3.on.surface : Material3.on.surfaceVariant
                                }
                                HoverHandler { id: chipHover }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        spot.launcher.setMode(chip.modelData[0])
                                        input.forceActiveFocus()
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    width: parent.width - 40
                    anchors.horizontalCenter: parent.horizontalCenter
                    height: 1
                    color: Material3.withAlpha(Material3.on.surface, 0.08)
                }

                Item { width: 1; height: 6 }

                // ── Rows ────────────────────────────────
                ListView {
                    id: list
                    width: parent.width
                    height: Math.min(spot.launcher.clipMode ? 424 : 300, contentHeight)
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: spot.launcher.rows

                    // One highlight for the whole list, flowing between rows
                    // instead of each row lighting up on its own. It lives in
                    // the content item, beneath the rows, so it scrolls with
                    // them.
                    LiquidSpan {
                        id: hlSpan
                        from: spot.offsets[Math.min(spot.launcher.selectedIndex, spot.offsets.length - 1)] || 0
                        to: spot.offsets[Math.min(spot.launcher.selectedIndex + 1, spot.offsets.length - 1)] || 0
                    }
                    Rectangle {
                        parent: list.contentItem
                        visible: spot.launcher.rows.length > 0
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
                        height: spot.rowHeight(modelData)
                        name: modelData.title
                        detail: modelData.detail
                        iconSource: modelData.icon
                        iconName: modelData.iconName
                        glyph: modelData.glyph
                        // Looked up here, not stored in the row: a preview
                        // arriving must not rebuild the whole list.
                        thumb: modelData.thumbKey !== ""
                            ? (ClipboardHistory.thumbs[modelData.thumbKey] || "") : ""
                        swatch: modelData.swatch
                        wrap: modelData.wrap
                        removable: modelData.removable
                        pinnable: modelData.pinnable
                        pinned: modelData.pinned
                        selected: spot.launcher.selectedIndex === index
                        copied: spot.launcher.copiedKey === modelData.key

                        onActivated: spot.launcher.activate(index)
                        onRemoveRequested: spot.launcher.remove(index)
                        onPinRequested: spot.launcher.togglePin(index)
                    }
                }

                // ── Empty state ─────────────────────────
                Item {
                    width: parent.width
                    height: visible ? (spot.launcher.clipMode ? 108 : 64) : 0
                    visible: spot.launcher.rows.length === 0

                    Column {
                        anchors.centerIn: parent
                        spacing: 6

                        Icon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            visible: spot.launcher.clipMode
                            name: "content_paste"
                            size: 22
                            color: Material3.withAlpha(Material3.on.surfaceVariant, 0.7)
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: spot.launcher.emptyText[0]
                            color: Material3.on.surfaceVariant
                            font.family: Material3.fontFamily
                            font.pixelSize: 13
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            visible: text !== ""
                            text: spot.launcher.emptyText[1]
                            color: Material3.withAlpha(Material3.on.surfaceVariant, 0.7)
                            font.family: Material3.fontFamily
                            font.pixelSize: 12
                        }
                    }
                }

                // ── Footer: key hints, or a question ────
                Item {
                    width: parent.width
                    height: 44

                    Row {
                        visible: !spot.launcher.confirm
                        anchors.left: parent.left
                        anchors.leftMargin: 24
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 16
                        Repeater {
                            model: spot.launcher.hints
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

                    Text {
                        visible: !!spot.launcher.confirm
                        anchors.left: parent.left
                        anchors.leftMargin: 24
                        anchors.right: buttons.left
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        elide: Text.ElideRight
                        text: spot.launcher.confirm ? spot.launcher.confirm.text : ""
                        color: Material3.on.surface
                        font.family: Material3.fontFamily
                        font.pixelSize: 13
                    }

                    Row {
                        id: buttons
                        anchors.right: parent.right
                        anchors.rightMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8

                        // The question's two answers. The ring marks the one
                        // Return will press; it starts on Cancel.
                        PillButton {
                            visible: !!spot.launcher.confirm
                            label: "Cancel"
                            armed: !spot.launcher.confirmArmed
                            onTapped: spot.launcher.answer(false)
                        }
                        PillButton {
                            visible: !!spot.launcher.confirm
                            label: spot.launcher.confirm ? spot.launcher.confirm.confirmText : ""
                            danger: true
                            filled: true
                            armed: spot.launcher.confirmArmed
                            onTapped: spot.launcher.answer(true)
                        }
                        PillButton {
                            visible: !spot.launcher.confirm && spot.launcher.clipMode
                                && ClipboardHistory.entries.length > 0
                            label: "Clear all"
                            danger: true
                            onTapped: spot.launcher.askWipe()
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

    component PillButton: Rectangle {
        id: pill

        property string label: ""
        // Red text; with `filled`, a red fill as well.
        property bool danger: false
        property bool filled: false
        // Return presses this one.
        property bool armed: false
        signal tapped()

        width: pillText.implicitWidth + 24
        height: 26
        radius: 13
        color: pill.filled
            ? Material3.withAlpha(Material3.error, pillArea.containsMouse ? 0.34 : 0.24)
            : Material3.withAlpha(pill.danger && pillArea.containsMouse ? Material3.error : Material3.on.surface,
                                  pillArea.containsMouse ? 0.16 : 0.06)
        border.width: pill.armed ? 2 : 1
        border.color: pill.armed
            ? Material3.withAlpha(pill.filled ? Material3.error : Material3.on.surface, 0.85)
            : Material3.withAlpha(pill.filled ? Material3.error : Material3.on.surface, pill.filled ? 0.4 : 0.08)
        Behavior on color { ColorAnimation { duration: Material3.durationShort } }

        Text {
            id: pillText
            anchors.centerIn: parent
            text: pill.label
            color: pill.danger ? Material3.error : Material3.on.surface
            font.family: Material3.fontFamily
            font.pixelSize: 12
            font.weight: Font.Medium
        }

        MouseArea {
            id: pillArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: pill.tapped()
        }
    }
}
