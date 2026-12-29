import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../components"
import "../themes"
import "../services"

// Volume toast — a small card near the bottom of the focused screen that
// shows the output level while it changes, then fades away. Reacts to the
// default sink itself rather than to the media-key binds, so any source of
// change (keys, wpctl, an app, the shade slider) is reflected the same way.
//
// Styled like the notification card: a cut panel with a lit rule down the
// leading edge, a mono uppercase label, and the shell's segmented meter.
PanelWindow {
    id: root

    property bool opened: false

    // Same focus-following as the Launcher: one instance, moved to whichever
    // output Hyprland reports as focused each time it is shown.
    function focusedScreen() {
        const mon = Hyprland.focusedMonitor
        if (!mon) return null
        const screens = Quickshell.screens
        for (let i = 0; i < screens.length; i++)
            if (screens[i].name === mon.name) return screens[i]
        return null
    }

    function show() {
        if (!root.opened) {
            const target = root.focusedScreen()
            if (target) root.screen = target
        }
        root.opened = true
        hideTimer.restart()
    }

    // A volume change that comes from switching (or first discovering) the
    // default sink is not the user turning the volume — the level simply
    // jumps to the new device's value, often a beat later once its audio
    // properties materialize. Ignore changes for a moment after that.
    property var _sink: null
    Timer { id: settleTimer; interval: 1500 }

    Connections {
        target: AudioService
        function onDefaultSinkChanged() {
            root._sink = AudioService.defaultSink
            settleTimer.restart()
        }
        function onVolumeChanged() { root._changed() }
        function onMutedChanged() { root._changed() }
    }
    function _changed() {
        if (AudioService.defaultSink !== root._sink) {
            root._sink = AudioService.defaultSink
            settleTimer.restart()
            return
        }
        if (!settleTimer.running) root.show()
    }
    Component.onCompleted: {
        root._sink = AudioService.defaultSink
        settleTimer.start()
    }

    Timer {
        id: hideTimer
        interval: 1500
        onTriggered: root.opened = false
    }

    property real revealProgress: opened ? 1 : 0
    Behavior on revealProgress {
        NumberAnimation {
            duration: Material3.durationMedium
            easing.type: Easing.OutCubic
        }
    }

    visible: revealProgress > 0.01

    // Editorial themes show the knob ring (KnobRing.qml) in the middle of
    // the screen, clear of the dock; other themes the card near the bottom.
    readonly property bool editorial: Material3.chromeEdges

    anchors.bottom: !root.editorial
    implicitWidth: root.editorial ? 180 : 300
    implicitHeight: root.editorial ? 180 : card.implicitHeight + 64

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-osd"
    exclusionMode: ExclusionMode.Ignore
    // Purely informational: an empty input region lets clicks fall through
    // to whatever is underneath while it is on screen.
    mask: Region {}

    color: "transparent"

    KnobRing {
        anchors.centerIn: parent
        visible: root.editorial
        reveal: root.revealProgress
        // The window has no anchors in editorial, so it sits centred.
        screen: root.screen
        windowX: ((root.screen ? root.screen.width : 1920) - root.implicitWidth) / 2
        windowY: ((root.screen ? root.screen.height : 1080) - root.implicitHeight) / 2
    }

    Surface {
        id: card
        visible: !root.editorial
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 48 - 12 * (1 - root.revealProgress)
        width: parent.width
        implicitHeight: content.implicitHeight + 24
        radius: Material3.shapeSM
        restColor: Material3.surfaceContainerHigh
        borderColorRest: Material3.outlineVariant
        opacity: root.revealProgress

        readonly property color accent: AudioService.muted
            ? Material3.on.surfaceVariant : Material3.primary

        Row {
            id: content
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: 12
            spacing: 10

            // Lit rule — full-height on the leading edge, as on toasts.
            Rectangle {
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 2
                color: card.accent
            }

            Column {
                width: parent.width - 2 - parent.spacing
                spacing: 6

                Item {
                    width: parent.width
                    implicitHeight: percent.implicitHeight

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - percent.width - 8
                        text: (AudioService.muted ? "Muted" : "Volume").toUpperCase()
                            + " · " + AudioService.label(AudioService.defaultSink)
                        color: card.accent
                        font.family: Material3.fontFamilyMono
                        font.pixelSize: Material3.labelSize
                        font.weight: Font.Bold
                        font.letterSpacing: 1.1
                        elide: Text.ElideRight
                    }

                    Text {
                        id: percent
                        anchors.right: parent.right
                        text: Math.round(osdSlider.shownValue * 100) + "%"
                        color: AudioService.muted ? Material3.on.surfaceVariant : Material3.on.surface
                        font.family: Material3.fontFamilyMono
                        font.pixelSize: Material3.titleSize
                        font.weight: Font.DemiBold
                        font.strikeout: AudioService.muted
                    }
                }

                // Same meter and range as the shade's volume slider (the
                // binds allow boosting to 200%), so the two read alike.
                MSlider {
                    id: osdSlider
                    width: parent.width
                    value: AudioService.volume
                    maxValue: 2.0
                    iconName: AudioService.volumeIcon
                    showReadout: false
                    fillColor: card.accent
                }
            }
        }
    }
}
