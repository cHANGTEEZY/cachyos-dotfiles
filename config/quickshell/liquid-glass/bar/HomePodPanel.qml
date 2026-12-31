import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import "../components"
import "../services"
import "../themes"

// HomePod controls, opened from the speaker in the menu bar: use it as this
// computer's sound output, set its volume, control what it is playing, and
// keep timers that ring on it.
PanelWindow {
    id: panel

    property bool open: false
    // Distance from the top of the screen to the card, set by the bar.
    property real topOffset: 38
    signal closeRequested()

    // How far open the card is, 0..1, as in WorldClockPanel.
    property real show: open ? 1 : 0
    Behavior on show {
        NumberAnimation { duration: Material3.durationMedium; easing.type: Easing.OutCubic }
    }

    // The helper stays connected only while the panel is open.
    property bool _held: false
    onOpenChanged: {
        if (open === _held) return
        _held = open
        if (open) {
            HomePod.hold()
            card.forceActiveFocus()
        } else {
            HomePod.release()
            timerField.text = ""
        }
    }
    Component.onDestruction: if (_held) HomePod.release()

    readonly property string status: !HomePod.known ? "Not found on this network"
        : HomePod.playing ? (HomePod.source !== "" ? "Playing from " + HomePod.source : "Playing")
        : HomePod.connecting ? "Connecting\u2026"
        : HomePod.connected ? "Ready"
        : HomePod.sink ? "Ready for sound" : "Not reachable"

    function addTimer() {
        const timer = Timers.parse(timerField.text)
        if (!timer) return
        Timers.start(timer.seconds, timer.label)
        timerField.text = ""
        card.forceActiveFocus()
    }

    visible: show > 0.01
    anchors.top: true
    anchors.left: true
    anchors.right: true
    anchors.bottom: true
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-shade"
    // Exclusive, because the timer field takes typing.
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Inline components cannot see this file's ids, so they carry their own
    // colors instead of reading them off the panel.
    component Label: Text {
        color: Material3.glassInk
        font.family: Material3.fontFamily
        font.pixelSize: 13
        elide: Text.ElideRight
        textFormat: Text.PlainText
    }

    // One group of controls: a shallow well in the glass.
    component Well: Rectangle {
        default property alias content: inner.data
        width: parent ? parent.width : 0
        height: inner.implicitHeight + 24
        radius: Material3.glassRadius(14)
        color: Material3.glassFill(0.06)
        border.width: 1
        border.color: Material3.glassFill(0.07)

        Column {
            id: inner
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 12
            spacing: 12
        }
    }

    component Switch: Item {
        id: toggle
        property bool on: false
        signal toggled()
        width: 40
        height: 24
        opacity: enabled ? 1 : 0.4

        Rectangle {
            anchors.fill: parent
            radius: 12
            color: toggle.on ? Material3.primary : Material3.glassFill(0.2)
            Behavior on color { ColorAnimation { duration: Material3.durationShort } }
        }
        Rectangle {
            x: toggle.on ? 18 : 2
            y: 2
            width: 20
            height: 20
            radius: 10
            color: toggle.on ? Material3.on.primary : "#fefefe"
            Behavior on x { NumberAnimation { duration: Material3.durationShort; easing.type: Easing.OutCubic } }
        }
        TapHandler { onTapped: toggle.toggled() }
    }

    // A bare icon with a round hover, for the transport. `lit` marks a mode
    // that is on.
    component IconButton: Item {
        id: button
        property string iconName: ""
        property real iconSize: 16
        property bool lit: false
        signal tapped()
        width: 34
        height: 34
        opacity: enabled ? 1 : 0.3

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: Material3.glassWash
            opacity: buttonHover.hovered && button.enabled ? 0.12 : 0
            Behavior on opacity { NumberAnimation { duration: Material3.durationShort } }
        }
        Icon {
            anchors.centerIn: parent
            name: button.iconName
            size: button.iconSize
            fill: true
            color: button.lit ? Material3.primary : Material3.glassInk
        }
        HoverHandler { id: buttonHover }
        TapHandler { onTapped: button.tapped() }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: panel.closeRequested()
    }

    Rectangle {
        id: card
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: panel.topOffset
        anchors.rightMargin: 10
        width: 340
        height: body.implicitHeight + 28
        radius: Material3.glassRadius(22)
        color: Material3.glassTint
        border.width: 1
        border.color: Material3.glassBorder
        opacity: panel.show
        scale: 0.94 + 0.06 * panel.show
        transformOrigin: Item.TopRight
        enabled: panel.open

        Glass { screen: panel.screen; follow: panel.show }

        focus: true
        Keys.onEscapePressed: panel.closeRequested()
        Keys.onSpacePressed: if (HomePod.canToggle) HomePod.toggle()

        // A click on the card leaves the timer field.
        MouseArea {
            anchors.fill: parent
            onClicked: card.forceActiveFocus()
        }

        Column {
            id: body
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 14
            spacing: 10

            // ── The speaker ──────────────────────────────────────
            Item {
                width: parent.width
                height: 62

                HomePodGlyph {
                    id: pod
                    anchors.left: parent.left
                    anchors.leftMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    on: HomePod.connected || HomePod.sink !== null
                    playing: HomePod.playing
                }
                Column {
                    anchors.left: pod.right
                    anchors.leftMargin: 14
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Label {
                        width: parent.width
                        text: HomePod.name
                        font.pixelSize: 17
                        font.weight: Font.DemiBold
                    }
                    Label {
                        width: parent.width
                        text: panel.status
                        color: Material3.glassDim
                        font.pixelSize: 12
                    }
                    Label {
                        width: parent.width
                        visible: HomePod.connected && HomePod.model !== ""
                        text: HomePod.model + " \u00b7 software " + HomePod.version
                        color: Material3.glassDim
                        font.pixelSize: 10
                    }
                }
            }

            // ── Sound output and volume ──────────────────────────
            Well {
                Item {
                    width: parent.width
                    height: 34

                    Column {
                        anchors.left: parent.left
                        anchors.right: outputSwitch.left
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Label {
                            width: parent.width
                            text: "Use as sound output"
                            font.weight: Font.Medium
                        }
                        Label {
                            width: parent.width
                            text: !HomePod.sink ? "AirPlay does not see it right now"
                                : HomePod.isOutput ? "Sound arrives about 2 seconds late"
                                : "Now: " + AudioService.label(AudioService.defaultSink)
                            color: Material3.glassDim
                            font.pixelSize: 11
                        }
                    }
                    Switch {
                        id: outputSwitch
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        enabled: HomePod.sink !== null
                        on: HomePod.isOutput
                        onToggled: HomePod.setOutput(!HomePod.isOutput)
                    }
                }

                Item {
                    width: parent.width
                    height: 26
                    enabled: HomePod.connected || HomePod.sink !== null
                    opacity: enabled ? 1 : 0.4

                    MacSlider {
                        id: volume
                        anchors.left: parent.left
                        anchors.right: percent.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        iconName: value > 0.5 ? "volume_up" : value > 0 ? "volume_down" : "volume_off"
                        onMoved: (value) => HomePod.setVolume(value)
                    }
                    Binding {
                        target: volume
                        property: "value"
                        value: HomePod.volume
                        when: !volume.dragging
                    }
                    Label {
                        id: percent
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 36
                        horizontalAlignment: Text.AlignRight
                        text: Math.round(volume.value * 100) + "%"
                        color: Material3.glassDim
                        font.pixelSize: 12
                    }
                }
            }

            // ── Now playing ──────────────────────────────────────
            Well {
                Item {
                    width: parent.width
                    height: 52

                    ClippingRectangle {
                        id: cover
                        width: 52
                        height: 52
                        radius: Material3.glassRadius(10)
                        color: Material3.glassFill(0.1)

                        Icon {
                            anchors.centerIn: parent
                            visible: coverImage.status !== Image.Ready
                            name: "music_note"
                            size: 22
                            color: Material3.glassDim
                        }
                        Image {
                            id: coverImage
                            anchors.fill: parent
                            source: HomePod.art
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            sourceSize.width: 104
                        }
                    }
                    Column {
                        anchors.left: cover.right
                        anchors.leftMargin: 12
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Label {
                            width: parent.width
                            text: HomePod.hasTrack ? HomePod.title : "Nothing playing"
                            font.weight: Font.DemiBold
                        }
                        Label {
                            width: parent.width
                            visible: text !== ""
                            text: HomePod.hasTrack ? HomePod.artist
                                : HomePod.isOutput ? "Play something on this PC" : "Ask Siri to play something"
                            color: Material3.glassDim
                            font.pixelSize: 12
                        }
                    }
                }

                // Position. A click or a drag seeks where the player allows it.
                Item {
                    id: track
                    visible: HomePod.length > 0
                    width: parent.width
                    height: 22
                    readonly property real shown: seekArea.pressed ? seekArea.at * HomePod.length : HomePod.position

                    Rectangle {
                        id: groove
                        y: 3
                        width: parent.width
                        height: seekHover.hovered && HomePod.canSeek ? 6 : 4
                        radius: height / 2
                        color: Material3.glassFill(0.16)

                        Rectangle {
                            width: parent.width * Math.max(0, Math.min(1, HomePod.length > 0 ? track.shown / HomePod.length : 0))
                            height: parent.height
                            radius: height / 2
                            color: Material3.glassInk
                        }
                    }
                    Label {
                        anchors.left: parent.left
                        anchors.bottom: parent.bottom
                        text: Timers.clock(track.shown)
                        color: Material3.glassDim
                        font.pixelSize: 10
                    }
                    Label {
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        text: "\u2212" + Timers.clock(HomePod.length - track.shown)
                        color: Material3.glassDim
                        font.pixelSize: 10
                    }
                    HoverHandler { id: seekHover }
                    MouseArea {
                        id: seekArea
                        anchors.fill: parent
                        enabled: HomePod.canSeek
                        preventStealing: true
                        readonly property real at: Math.max(0, Math.min(1, mouseX / width))
                        onReleased: HomePod.seek(at * HomePod.length)
                    }
                }

                Item {
                    visible: HomePod.hasTrack
                    width: parent.width
                    height: 40

                    Row {
                        anchors.centerIn: parent
                        spacing: 14

                        IconButton {
                            anchors.verticalCenter: parent.verticalCenter
                            iconName: "shuffle"
                            enabled: HomePod.canShuffle
                            lit: HomePod.shuffle
                            onTapped: HomePod.toggleShuffle()
                        }
                        IconButton {
                            anchors.verticalCenter: parent.verticalCenter
                            iconName: "skip_prev"
                            iconSize: 20
                            enabled: HomePod.canPrevious
                            onTapped: HomePod.previous()
                        }
                        Rectangle {
                            width: 40
                            height: 40
                            radius: 20
                            color: Material3.glassInk
                            opacity: !HomePod.canToggle ? 0.3 : playHover.hovered ? 0.85 : 1

                            Icon {
                                anchors.centerIn: parent
                                name: HomePod.playing ? "pause" : "play"
                                size: 19
                                fill: true
                                color: Material3.surface
                            }
                            HoverHandler { id: playHover }
                            TapHandler { onTapped: if (HomePod.canToggle) HomePod.toggle() }
                        }
                        IconButton {
                            anchors.verticalCenter: parent.verticalCenter
                            iconName: "skip_next"
                            iconSize: 20
                            enabled: HomePod.canNext
                            onTapped: HomePod.next()
                        }
                        IconButton {
                            anchors.verticalCenter: parent.verticalCenter
                            iconName: HomePod.repeat === "track" ? "repeat_one" : "repeat"
                            enabled: HomePod.canRepeat
                            lit: HomePod.repeat !== "off"
                            onTapped: HomePod.cycleRepeat()
                        }
                    }
                }
            }

            // ── Timers ───────────────────────────────────────────
            Well {
                Item {
                    width: parent.width
                    height: 16

                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Timers"
                        font.weight: Font.Medium
                    }
                    Label {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: HomePod.sink ? "Ring on " + HomePod.name : "Ring on this PC"
                        color: Material3.glassDim
                        font.pixelSize: 11
                    }
                }

                Rectangle {
                    visible: Timers.ringing.length > 0
                    width: parent.width
                    height: 44
                    radius: Material3.glassRadius(10)
                    color: Material3.primary

                    Label {
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        anchors.right: stopButton.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        text: Timers.ringing.map(t => t.label).join(", ")
                        color: Material3.on.primary
                        font.weight: Font.DemiBold
                    }
                    Rectangle {
                        id: stopButton
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        width: 56
                        height: 28
                        radius: 14
                        color: Material3.withAlpha(Material3.on.primary, stopHover.hovered ? 0.3 : 0.18)

                        Label {
                            anchors.centerIn: parent
                            text: "Stop"
                            color: Material3.on.primary
                            font.weight: Font.DemiBold
                            font.pixelSize: 12
                        }
                        HoverHandler { id: stopHover }
                        TapHandler { onTapped: Timers.stopRinging() }
                    }
                }

                Flickable {
                    visible: Timers.timers.length > 0
                    width: parent.width
                    // Four show at once; a longer list scrolls.
                    height: Math.min(contentHeight, 176)
                    contentHeight: timerList.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds
                    clip: true

                    Column {
                        id: timerList
                        width: parent.width

                        Repeater {
                            model: Timers.timers

                            delegate: Item {
                                id: timerRow
                                required property var modelData
                                readonly property bool paused: !(modelData.endsAt > 0)
                                readonly property real remaining: Timers.leftOf(modelData)

                                width: timerList.width
                                height: 44

                                // What is left, as a ring around pause and resume.
                                Item {
                                    id: ring
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 34
                                    height: 34

                                    Shape {
                                        anchors.fill: parent
                                        preferredRendererType: Shape.CurveRenderer
                                        ShapePath {
                                            strokeWidth: 3
                                            strokeColor: Material3.glassFill(0.16)
                                            fillColor: "transparent"
                                            PathAngleArc { centerX: 17; centerY: 17; radiusX: 15; radiusY: 15; startAngle: 0; sweepAngle: 360 }
                                        }
                                        ShapePath {
                                            strokeWidth: 3
                                            strokeColor: timerRow.paused ? Material3.glassDim : Material3.primary
                                            fillColor: "transparent"
                                            capStyle: ShapePath.RoundCap
                                            PathAngleArc {
                                                centerX: 17; centerY: 17; radiusX: 15; radiusY: 15
                                                startAngle: -90
                                                sweepAngle: 360 * Math.min(1, timerRow.remaining / timerRow.modelData.seconds)
                                            }
                                        }
                                    }
                                    Icon {
                                        anchors.centerIn: parent
                                        name: timerRow.paused ? "play" : "pause"
                                        size: 12
                                        fill: true
                                        color: Material3.glassInk
                                    }
                                    TapHandler { onTapped: Timers.togglePaused(timerRow.modelData.id) }
                                }
                                Column {
                                    anchors.left: ring.right
                                    anchors.leftMargin: 12
                                    anchors.right: cancelButton.left
                                    anchors.rightMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter

                                    Label {
                                        text: Timers.clock(timerRow.remaining)
                                        color: timerRow.paused ? Material3.glassDim : Material3.glassInk
                                        font.pixelSize: 18
                                        font.weight: Font.Medium
                                        font.features: { "tnum": 1 }
                                    }
                                    Label {
                                        width: parent.width
                                        text: (timerRow.modelData.label || Timers.words(timerRow.modelData.seconds))
                                            + (timerRow.paused ? " \u00b7 paused"
                                                : " \u00b7 " + Qt.formatTime(new Date(timerRow.modelData.endsAt), "h:mm AP"))
                                        color: Material3.glassDim
                                        font.pixelSize: 11
                                    }
                                }
                                IconButton {
                                    id: cancelButton
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 28
                                    height: 28
                                    iconName: "close"
                                    iconSize: 13
                                    onTapped: Timers.cancel(timerRow.modelData.id)
                                }
                            }
                        }
                    }
                }

                Row {
                    id: presets
                    width: parent.width
                    spacing: 6

                    Repeater {
                        model: [1, 5, 10, 15, 30, 60]

                        delegate: Rectangle {
                            id: preset
                            required property int modelData
                            width: (presets.width - 5 * presets.spacing) / 6
                            height: 38
                            radius: Material3.glassRadius(10)
                            color: Material3.glassFill(presetHover.hovered ? 0.18 : 0.09)

                            Column {
                                anchors.centerIn: parent
                                Label {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: preset.modelData === 60 ? "1" : preset.modelData
                                    font.weight: Font.DemiBold
                                }
                                Label {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: preset.modelData === 60 ? "hr" : "min"
                                    color: Material3.glassDim
                                    font.pixelSize: 9
                                }
                            }
                            HoverHandler { id: presetHover }
                            TapHandler { onTapped: Timers.start(preset.modelData * 60, "") }
                        }
                    }
                }

                Rectangle {
                    id: field
                    readonly property var parsed: Timers.parse(timerField.text)
                    width: parent.width
                    height: 32
                    radius: Material3.glassRadius(10)
                    color: Material3.glassFill(0.08)
                    border.width: 1
                    border.color: timerField.activeFocus ? Material3.glassFill(0.32) : Material3.glassFill(0.08)

                    Icon {
                        id: fieldIcon
                        anchors.left: parent.left
                        anchors.leftMargin: 9
                        anchors.verticalCenter: parent.verticalCenter
                        name: "timer"
                        size: 15
                        color: Material3.glassDim
                    }
                    TextInput {
                        id: timerField
                        anchors.left: fieldIcon.right
                        anchors.leftMargin: 7
                        anchors.right: startButton.left
                        anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        color: Material3.glassInk
                        font.family: Material3.fontFamily
                        font.pixelSize: 13
                        selectionColor: Material3.primary
                        selectedTextColor: Material3.on.primary
                        selectByMouse: true
                        maximumLength: 60
                        clip: true
                        onAccepted: panel.addTimer()

                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: timerField.text.length === 0
                            text: "12 pasta, or 1h 30m"
                            color: Material3.glassFill(0.4)
                        }
                    }
                    Rectangle {
                        id: startButton
                        anchors.right: parent.right
                        anchors.rightMargin: 5
                        anchors.verticalCenter: parent.verticalCenter
                        width: 46
                        height: 22
                        radius: Material3.glassRadius(7)
                        visible: timerField.text !== ""
                        opacity: field.parsed ? 1 : 0.4
                        color: field.parsed ? Material3.primary : Material3.glassFill(0.14)

                        Label {
                            anchors.centerIn: parent
                            text: "Start"
                            color: field.parsed ? Material3.on.primary : Material3.glassInk
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                        }
                        TapHandler { onTapped: panel.addTimer() }
                    }
                }
            }

            // ── What is missing ──────────────────────────────────
            Rectangle {
                visible: !HomePod.installed || (!HomePod.known && !HomePod.connecting)
                width: parent.width
                height: setupText.implicitHeight + 20
                radius: Material3.glassRadius(10)
                color: Material3.glassFill(setupHover.hovered ? 0.16 : 0.09)

                Label {
                    id: setupText
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.margins: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: !HomePod.installed
                        ? "Set up HomePod control\u2026 Without it, only sound output and timers work."
                        : "Set up AirPlay again\u2026 The HomePod has to be on the same network as this PC."
                    font.pixelSize: 12
                    wrapMode: Text.WordWrap
                    elide: Text.ElideNone
                }
                HoverHandler { id: setupHover }
                TapHandler {
                    onTapped: {
                        AirPlay.setup()
                        panel.closeRequested()
                    }
                }
            }
        }
    }
}
