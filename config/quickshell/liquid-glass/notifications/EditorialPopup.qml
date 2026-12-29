import QtQuick
import Quickshell
import Quickshell.Wayland
import Qt5Compat.GraphicalEffects
import "../components"
import "../themes"
import "../services"

// Editorial notifications ("slip"): one notification at a time, set like a
// headline on a glass slip at the top centre; the app and time sit on a thin
// rule above it. Anything else waits as small chips underneath, so a new
// arrival never replaces what you're reading. Click a chip to bring it up.
//
// Only the slip counts down (hovering pauses it); waiting chips don't expire.
// Critical notifications take the slip at once and never time out.
PanelWindow {
    id: popup

    // [{ entry, id }]; queue[0] is on the slip, the rest are chips.
    property var queue: []
    readonly property var current: queue.length > 0 ? queue[0] : null
    readonly property var waiting: queue.slice(1)

    readonly property string placement: NotificationStore.popupPosition
    readonly property bool atBottom: placement === "bottom-right"
    readonly property real slipWidth: Math.min(620, screen ? screen.width * 0.42 : 620)

    anchors.top: !atBottom
    anchors.bottom: atBottom
    anchors.right: placement !== "top-center"
    margins.bottom: atBottom ? 76 : 0       // clear of the dock

    implicitWidth: slipWidth + 40
    implicitHeight: content.implicitHeight + 40

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-notification-popup"
    // Clicking Reply needs the keyboard; nothing else does.
    WlrLayershell.keyboardFocus: slip.replying ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: queue.length > 0 || slipWrap.opacity > 0.01
    // Only the slip and chips take clicks; the margins around them don't.
    mask: Region { item: content }

    Connections {
        target: NotificationStore
        function onPopupRequested(entry) {
            if (DndStore.active) return
            const t = { entry: entry, id: entry.notification.id }
            const q = popup.queue.filter(x => x.id !== t.id)   // a replaced notification
            if (q.length === 0 || entry.urgency === 2) popup.queue = [t, ...q]
            else popup.queue = [...q, t]
        }
        // Closed elsewhere (dismissed from the panel, or by the app).
        function onNotificationsChanged() {
            const live = NotificationStore.notifications
            // Match by id: entries are copied as they pass through properties.
            const q = popup.queue.filter(t => live.some(e => e.notification && e.notification.id === t.id))
            if (q.length !== popup.queue.length) popup.queue = q
        }
    }

    // Take the slip down; the next chip, if any, comes up.
    function next() {
        popup.queue = popup.queue.slice(1)
        slip.replying = false
    }
    function bringUp(t) {
        popup.queue = [t, ...popup.queue.filter(x => x !== t)]
        slip.replying = false
    }

    Timer {
        id: countdown
        interval: popup.current ? NotificationStore.timeoutFor(popup.current.entry.urgency) : 0
        running: interval > 0 && !hover.hovered && !slip.replying
        // Repeating, so it never switches itself off: a one-shot Timer clears
        // `running` when it fires, which breaks this binding for good.
        repeat: true
        onTriggered: popup.next()
    }
    // A new slip restarts the countdown.
    onCurrentChanged: if (countdown.running) countdown.restart()

    function stripMarkup(s) {
        return (s || "").replace(/<br\s*\/?>/gi, " ").replace(/<[^>]+>/g, "")
            .replace(/&amp;/g, "&").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, "\"")
    }
    function avatarFor(entry) {
        const img = entry ? entry.image : ""
        if (!img) return ""
        if (/^([a-z]+:|\/)/.test(img)) return img
        return Quickshell.hasThemeIcon(img) ? Quickshell.iconPath(img) : ""
    }

    readonly property color ink: Material3.on.surface
    readonly property color dim: Material3.on.surfaceVariant
    readonly property color warm: Material3.darkMode ? "#e8a49c" : "#b4473b"
    readonly property color glassColor: Material3.darkMode
        ? Material3.withAlpha(Material3.surfaceContainer, 0.72) : Material3.withAlpha(Material3.surface, 0.82)

    Column {
        id: content
        width: popup.slipWidth
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: popup.atBottom ? undefined : parent.top
        anchors.bottom: popup.atBottom ? parent.bottom : undefined
        anchors.topMargin: 14
        anchors.bottomMargin: 14
        spacing: 10

        // ── The slip ─────────────────────────────────────────────
        Item {
            id: slipWrap
            width: parent.width
            height: slip.implicitHeight
            Behavior on height { SpringAnimation { spring: 4; damping: 0.42; epsilon: 0.3 } }

            // Drops in from the edge on a spring; fades when the queue empties.
            opacity: popup.current ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: popup.current ? 160 : 260 } }
            property real drop: popup.current ? 0 : 1
            Behavior on drop { SpringAnimation { spring: 3.5; damping: 0.38; epsilon: 0.005 } }
            transform: Translate { y: (popup.atBottom ? 18 : -18) * slipWrap.drop }

            // Diffuse shadow: core well inside the slip, wide soft blur.
            RectangularGlow {
                x: parent.width * 0.14
                width: parent.width * 0.72
                y: parent.height * 0.5
                height: Math.max(1, parent.height * 0.5 - 22)
                glowRadius: 30
                cornerRadius: 30
                spread: 0
                color: Qt.rgba(0, 0, 0, Material3.darkMode ? 0.3 : 0.1)
            }

            Rectangle {
                id: slip
                anchors.fill: parent
                radius: 22
                color: popup.glassColor
                border.width: 1
                border.color: popup.current && popup.current.entry.urgency === 2
                    ? Material3.withAlpha(popup.warm, 0.55)
                    : Material3.withAlpha(Material3.on.surface, 0.08)

                property bool replying: false
                readonly property var entry: popup.current ? popup.current.entry : null
                implicitHeight: body.implicitHeight + 36

                HoverHandler { id: hover }
                // Clicking the slip itself (not a button) opens it: runs the
                // app's default action, if any, and clears it. Letting it time
                // out instead leaves it under "Missed" in the dock panel.
                TapHandler {
                    onTapped: {
                        if (slip.entry) NotificationStore.activate(slip.entry)
                        popup.next()
                    }
                }
                // Buttons: labelled actions only. "default" is the click above.
                readonly property var buttons: entry
                    ? entry.actions.filter(a => a.text && a.identifier !== "default") : []

                // The rim bends what's around the slip (live, while shown).
                Refraction {
                    target: slip
                    screen: popup.screen
                    source: "screen"
                    radius: slip.radius
                    windowX: popup.placement === "top-center"
                        ? ((popup.screen ? popup.screen.width : 1920) - popup.implicitWidth) / 2
                        : (popup.screen ? popup.screen.width : 1920) - popup.implicitWidth
                    windowY: popup.atBottom
                        ? (popup.screen ? popup.screen.height : 1080) - 76 - popup.implicitHeight : 0
                    follow: Qt.point(slipWrap.drop, slipWrap.y)
                    // Zero when nothing is on the slip, which stops the capture.
                    strength: popup.current ? (Material3.darkMode ? 1 : 0.6) : 0
                }

                ShaderEffect {
                    anchors.fill: parent
                    fragmentShader: Qt.resolvedUrl("../dock/droplet.frag.qsb")
                    property vector2d itemSize: Qt.vector2d(width, height)
                    property real radius: slip.radius
                    property real angle: edge.angle
                    property real strength: (edge.hovered ? 0.7 : 0.45) * (Material3.darkMode ? 1 : 0.6)
                    Behavior on strength { NumberAnimation { duration: Material3.durationLong } }
                }

                Column {
                    id: body
                    x: 22
                    y: 18
                    width: parent.width - 44
                    spacing: 8
                    // Swapping to another notification crossfades the text.
                    opacity: 1
                    Connections {
                        target: popup
                        function onCurrentChanged() { swap.restart() }
                    }
                    SequentialAnimation {
                        id: swap
                        NumberAnimation { target: body; property: "opacity"; from: 0.2; to: 1; duration: 260; easing.type: Easing.OutCubic }
                    }

                    // App · rule · time
                    Row {
                        width: parent.width
                        spacing: 10
                        Item {
                            visible: avatar.status === Image.Ready
                            width: visible ? 22 : 0
                            height: 22
                            anchors.verticalCenter: parent.verticalCenter
                            Image {
                                id: avatar
                                anchors.fill: parent
                                source: popup.avatarFor(slip.entry)
                                sourceSize: Qt.size(44, 44)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                visible: false
                            }
                            OpacityMask {
                                anchors.fill: parent
                                source: avatar
                                maskSource: Rectangle { width: 22; height: 22; radius: 11 }
                            }
                        }
                        Text {
                            id: appLabel
                            anchors.verticalCenter: parent.verticalCenter
                            text: slip.entry ? (slip.entry.appName || "Notification")
                                  + (slip.entry.urgency === 2 ? "  ·  urgent" : "") : ""
                            color: slip.entry && slip.entry.urgency === 2 ? popup.warm : popup.dim
                            font.family: Material3.fontFamily
                            font.pixelSize: 12
                        }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.max(0, parent.width - appLabel.width - timeLabel.width
                                            - (avatar.status === Image.Ready ? 32 : 0) - 20)
                            height: 1
                            color: Material3.withAlpha(Material3.on.surface, 0.1)
                        }
                        Text {
                            id: timeLabel
                            anchors.verticalCenter: parent.verticalCenter
                            text: popup.queue.length > 1 ? "now  ·  " + popup.queue.length : "now"
                            color: popup.dim
                            font.family: Material3.fontFamily
                            font.pixelSize: 12
                        }
                    }

                    // Headline
                    Text {
                        width: parent.width
                        text: slip.entry ? popup.stripMarkup(slip.entry.summary) : ""
                        color: popup.ink
                        font.family: Material3.fontFamily
                        font.pixelSize: 22
                        font.weight: Font.Light
                        font.letterSpacing: -0.3
                        lineHeight: 1.12
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }
                    Text {
                        width: parent.width
                        visible: text !== ""
                        text: slip.entry ? popup.stripMarkup(slip.entry.body) : ""
                        color: Material3.withAlpha(popup.ink, 0.68)
                        font.family: Material3.fontFamily
                        font.pixelSize: 14
                        lineHeight: 1.25
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                    }

                    // Actions
                    Flow {
                        width: parent.width
                        spacing: 8
                        topPadding: 4
                        visible: slip.entry && !slip.replying
                                 && (slip.buttons.length > 0 || slip.entry.hasInlineReply)
                        SlipPill {
                            visible: slip.entry && slip.entry.hasInlineReply
                            text: "Reply"
                            primary: true
                            onClicked: { slip.replying = true; replyInput.forceActiveFocus() }
                        }
                        Repeater {
                            model: slip.buttons
                            SlipPill {
                                required property var modelData
                                text: modelData.text
                                onClicked: { NotificationStore.invokeAction(slip.entry, modelData); popup.next() }
                            }
                        }
                    }

                    // Inline reply
                    Rectangle {
                        visible: slip.replying
                        width: parent.width
                        height: 38
                        radius: 19
                        color: Material3.withAlpha(Material3.on.surface, 0.06)
                        border.width: 1
                        border.color: Material3.withAlpha(Material3.on.surface, 0.12)
                        TextInput {
                            id: replyInput
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 16
                            verticalAlignment: TextInput.AlignVCenter
                            color: popup.ink
                            font.family: Material3.fontFamily
                            font.pixelSize: 14
                            clip: true
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: replyInput.text.length === 0
                                text: slip.entry && slip.entry.inlineReplyPlaceholder
                                      ? slip.entry.inlineReplyPlaceholder : "Reply…"
                                color: popup.dim
                                font: replyInput.font
                            }
                            Keys.onReturnPressed: {
                                NotificationStore.sendInlineReply(slip.entry, text)
                                text = ""
                                popup.next()
                            }
                            Keys.onEscapePressed: { text = ""; slip.replying = false }
                        }
                    }
                }

                ChromeEdge {
                    id: edge
                    radius: slip.radius
                    restIntensity: 0.3
                    hoverIntensity: 0.6
                }
            }
        }

        // ── Waiting chips ────────────────────────────────────────
        Item {
            width: parent.width
            height: chipRow.height
            visible: popup.waiting.length > 0
        Row {
            id: chipRow
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 8

            Repeater {
                model: popup.waiting.slice(0, 3)
                SlipChip {
                    required property var modelData
                    entry: modelData.entry
                    warm: popup.warm
                    glassColor: popup.glassColor
                    onClicked: popup.bringUp(modelData)
                }
            }
            SlipChip {
                visible: popup.waiting.length > 3
                label: "+" + (popup.waiting.length - 3)
                glassColor: popup.glassColor
                onClicked: popup.bringUp(popup.waiting[3])
            }
        }
        }
    }
}
