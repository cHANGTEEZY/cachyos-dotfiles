import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import "../components"
import "../themes"
import "../services"
import "../notifications"

// Android-style pull-down quick-settings shade. `openTarget` is the logical
// open/closed state; `liveProgress` lets the bar's drag rubber-band the
// reveal before settling (spring) to whichever state the gesture implies.
PanelWindow {
    id: shade

    property bool openTarget: false
    property real liveProgress: 0
    property bool dragging: false

    // Which long-pressed tile's inline picker is open: "" | "wifi" | "bluetooth"
    property string expandedPanel: ""

    // Height follows the content rather than a fixed 620: expanding a picker
    // adds a panel's worth of rows, and a hardcoded card silently clipped
    // whatever no longer fit. Clamped to the screen so a long device list
    // scrolls the shade rather than running off the bottom of the display.
    readonly property real cardHeight: Math.min(
        shade.screen ? shade.screen.height * 0.86 : 620,
        contentCol.implicitHeight + powerRow.height + 96)
    readonly property real revealProgress: dragging
        ? liveProgress
        : (openTarget ? 1 : 0)

    // Name of the currently-connected Wi-Fi network, or "" if none.
    readonly property string activeWifiName: {
        const devices = Networking.devices ? Networking.devices.values : []
        for (let i = 0; i < devices.length; i++) {
            const nets = devices[i].networks ? devices[i].networks.values : []
            for (let j = 0; j < nets.length; j++) {
                if (nets[j].connected) return nets[j].name
            }
        }
        return ""
    }

    // Name of a currently-connected Bluetooth device, or "" if none.
    readonly property string connectedBtName: {
        const devices = Bluetooth.devices ? Bluetooth.devices.values : []
        for (let i = 0; i < devices.length; i++) {
            if (devices[i].connected) return devices[i].name || devices[i].deviceName
        }
        return ""
    }

    function toggle() { openTarget = !openTarget }
    function close()  { openTarget = false }
    function settle(shouldOpen) {
        dragging = false
        openTarget = shouldOpen
    }

    anchors.top: true
    anchors.left: true
    anchors.right: true
    implicitHeight: cardHeight + 36

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: revealProgress > 0.05 ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-shade"
    exclusionMode: ExclusionMode.Ignore

    color: "transparent"
    visible: revealProgress > 0.001

    PwObjectTracker { objects: [Pipewire.defaultAudioSink] }

    // ── Outside-tap-to-close catchers (no visible scrim) ─────────
    // Two side strips flanking the card rather than one full-width
    // layer underneath it — a single overlapping catcher would
    // passively grab the same tap as handlers inside the card (e.g.
    // the split-button chevron), firing close() right alongside
    // whatever the inner control does.
    Item {
        anchors.left: parent.left
        anchors.right: cardClip.left
        anchors.top: parent.top
        height: shade.cardHeight

        TapHandler {
            onTapped: shade.close()
        }
    }
    Item {
        anchors.left: cardClip.right
        anchors.right: parent.right
        anchors.top: parent.top
        height: shade.cardHeight

        TapHandler {
            onTapped: shade.close()
        }
    }

    // ── Card ─────────────────────────────────────────────────────
    Item {
        id: cardClip
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: parent.width * 0.7
        height: shade.cardHeight
        clip: true

        // springs into view; live drag overrides the spring target
        y: -height + height * shade.revealProgress

        Behavior on y {
            enabled: !shade.dragging
            SpringAnimation {
                mass: Material3.springMass
                spring: Material3.springStiffness
                damping: Material3.springDamping
            }
        }

        Surface {
            id: card
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: shade.cardHeight
            radius: 0
            topLeftRadius: 0
            topRightRadius: 0
            bottomLeftRadius: Material3.shapeLG
            bottomRightRadius: Material3.shapeLG
            restColor: Material3.surfaceContainerHigh

            Column {
                id: contentCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: powerRow.top
                anchors.margins: 22
                anchors.topMargin: 36
                anchors.bottomMargin: 12
                spacing: 18
                clip: true

                // ── Header ───────────────────────────────────────
                Row {
                    width: parent.width
                    spacing: 12

                    Column {
                        spacing: 2
                        width: parent.width - 48 - 12

                        SystemClock { id: shadeClock; precision: SystemClock.Minutes }

                        Text {
                            text: Qt.formatTime(shadeClock.date, "HH:mm")
                            color: Material3.on.surface
                            font.family: Material3.fontFamilyMono
                            font.pixelSize: Material3.displaySize
                            font.weight: Font.Light
                        }
                        Text {
                            text: Qt.formatDate(shadeClock.date, "dddd, MMMM d")
                            color: Material3.on.surfaceVariant
                            font.family: Material3.fontFamily
                            font.pixelSize: Material3.bodySize
                        }
                    }

                    IconButton {
                        iconName: "settings"
                        diameter: 44
                        accent: Material3.on.surfaceVariant
                        onClicked: Quickshell.execDetached(["qs", "--no-duplicate", "-p", Quickshell.shellPath("ControlCenter.qml")])
                    }
                }

                // ── Quick toggle grid ────────────────────────────
                Grid {
                    width: parent.width
                    columns: 3
                    rowSpacing: 10
                    columnSpacing: 10

                    QuickToggle {
                        width: (parent.width - 20) / 3
                        iconName: Networking.wifiEnabled ? "wifi" : "wifi_off"
                        label: Networking.wifiEnabled && shade.activeWifiName !== "" ? shade.activeWifiName : "Wi-Fi"
                        checked: Networking.wifiEnabled
                        showDropdown: true
                        onToggled: Networking.wifiEnabled = !Networking.wifiEnabled
                        onLongPressed: shade.expandedPanel = (shade.expandedPanel === "wifi" ? "" : "wifi")
                    }
                    QuickToggle {
                        width: (parent.width - 20) / 3
                        iconName: Bluetooth.defaultAdapter && Bluetooth.defaultAdapter.enabled ? "bluetooth" : "bluetooth_disabled"
                        label: shade.connectedBtName !== "" ? shade.connectedBtName : "Bluetooth"
                        checked: Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.enabled : false
                        showDropdown: true
                        onToggled: {
                            if (Bluetooth.defaultAdapter)
                                Bluetooth.defaultAdapter.enabled = !Bluetooth.defaultAdapter.enabled
                        }
                        onLongPressed: shade.expandedPanel = (shade.expandedPanel === "bluetooth" ? "" : "bluetooth")
                    }
                    QuickToggle {
                        id: dndToggle
                        width: (parent.width - 20) / 3
                        iconName: "dnd"
                        label: "Do Not Disturb"
                        checked: DndStore.active
                        onToggled: DndStore.setActive(!checked)
                    }
                    QuickToggle {
                        id: airplaneToggle
                        width: (parent.width - 20) / 3
                        iconName: "airplane"
                        label: "Airplane mode"
                        checked: rfkillStatus.blocked
                        onToggled: rfkillStatus.setBlocked(!checked)
                    }
                    QuickToggle {
                        id: themeToggle
                        width: (parent.width - 20) / 3
                        iconName: Material3.darkMode ? "dark_mode" : "light_mode"
                        label: Material3.darkMode ? "Dark theme" : "Light theme"
                        checked: Material3.darkMode
                        onToggled: Material3.toggleDark()
                    }
                    QuickToggle {
                        width: (parent.width - 20) / 3
                        iconName: "tune"
                        label: "Appearance"
                        checked: false
                        onToggled: Quickshell.execDetached(["nwg-look"])
                    }
                }

                // ── Inline long-press picker (Wi-Fi / Bluetooth) ──
                // Explicitly scoped to the two radio panels: `expandedPanel`
                // also carries "output", which belongs to the picker beneath
                // the volume slider — binding this one to the raw value made
                // the output list render in both places at once.
                DevicePicker {
                    width: parent.width
                    mode: (shade.expandedPanel === "wifi"
                           || shade.expandedPanel === "bluetooth")
                          ? shade.expandedPanel : ""
                }

                // ── Sliders ──────────────────────────────────────
                Column {
                    width: parent.width
                    spacing: 10

                    MSlider {
                        id: volumeSlider
                        width: parent.width
                        // Icon reflects the *current output device*, so a
                        // connected headset is visible at a glance rather
                        // than the slider silently driving something else.
                        iconName: AudioService.volumeIcon
                        maxValue: 2.0
                        onMoved: (v) => AudioService.setDefaultVolume(v)

                        // Live two-way sync: external changes (media keys,
                        // other apps) push into the slider, but only while
                        // the user isn't actively dragging it — otherwise
                        // the binding would fight the gesture.
                        Binding {
                            target: volumeSlider
                            property: "value"
                            value: AudioService.volume
                            when: !volumeSlider.dragging
                        }
                    }

                    // Which device the slider above is driving. Tapping opens
                    // the output picker — the fix for a connected Bluetooth
                    // headset that PipeWire has not made default, where the
                    // slider would otherwise move the laptop speakers.
                    Item {
                        width: parent.width
                        implicitHeight: 30

                        Surface {
                            id: outputChip
                            anchors.fill: parent
                            radius: Material3.shapeSM
                            restColor: shade.expandedPanel === "output"
                                ? Material3.withAlpha(Material3.primary, 0.12)
                                : Material3.surfaceContainerHigh

                            StateLayer {
                                color: Material3.primary
                                radius: outputChip.radius
                                onTapped: shade.expandedPanel =
                                    (shade.expandedPanel === "output" ? "" : "output")
                            }

                            Row {
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 8

                                Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: AudioService.iconFor(AudioService.defaultSink)
                                    size: 16
                                    color: Material3.primary
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 60
                                    text: AudioService.label(AudioService.defaultSink)
                                    color: Material3.on.surface
                                    font.family: Material3.fontFamilyMono
                                    font.pixelSize: Material3.labelSize
                                    elide: Text.ElideRight
                                }
                                Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: "expand_more"
                                    size: 16
                                    color: Material3.on.surfaceVariant
                                    rotation: shade.expandedPanel === "output" ? 180 : 0
                                    Behavior on rotation {
                                        NumberAnimation { duration: Material3.durationShort }
                                    }
                                }
                            }
                        }
                    }

                    // Output picker, directly under the chip that opens it.
                    DevicePicker {
                        width: parent.width
                        mode: shade.expandedPanel === "output" ? "output" : ""
                    }

                    MSlider {
                        id: brightnessSlider
                        width: parent.width
                        iconName: "brightness"
                        fillColor: Material3.tertiary
                        onCommitted: (v) => brightnessProc.setBrightness(v)

                        Binding {
                            target: brightnessSlider
                            property: "value"
                            value: brightnessProc.current
                            when: !brightnessSlider.dragging
                        }
                    }
                }

                // ── Media ────────────────────────────────────────
                MediaCard { width: parent.width }

                // ── Stats row ────────────────────────────────────
                Row {
                    width: parent.width
                    spacing: 10

                    StatChip { iconName: "speed";  value: SystemStats.cpuLabel }
                    StatChip { iconName: "memory"; value: SystemStats.memLabel }
                    StatChip {
                        iconName: Networking.wifiEnabled ? "wifi" : "wifi_off"
                        value: Networking.wifiEnabled
                               ? (shade.activeWifiName !== "" ? shade.activeWifiName : "online")
                               : "offline"
                    }
                }

                // ── Notifications ────────────────────────────────
                NotificationList { width: parent.width }

            }

            // ── Power row — pinned to the card's bottom-right corner so
            // it never gets compressed/clipped by the Column's flow layout.
            Row {
                id: powerRow
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 22
                spacing: 10

                IconButton {
                    iconName: "lock"
                    diameter: 44
                    accent: Material3.on.surfaceVariant
                    onClicked: Quickshell.execDetached([Quickshell.shellPath("scripts/lock.sh")])
                }
                // Reboot and power off both confirm first — they are two
                // 44px targets sitting directly under a drag gesture, and an
                // unlucky tap costs the user every unsaved thing they have
                // open. Lock is left immediate: it is recoverable.
                IconButton {
                    iconName: "restart"
                    diameter: 44
                    accent: Material3.error
                    onClicked: powerConfirm.ask({
                        title: "Restart",
                        message: "Restart now? Unsaved work in open applications will be lost.",
                        confirmText: "Restart",
                        iconName: "restart",
                        onConfirm: () => Quickshell.execDetached(["systemctl", "reboot"])
                    })
                }
                IconButton {
                    iconName: "power"
                    diameter: 44
                    accent: Material3.error
                    onClicked: powerConfirm.ask({
                        title: "Power off",
                        message: "Shut down now? Unsaved work in open applications will be lost.",
                        confirmText: "Power off",
                        iconName: "power",
                        onConfirm: () => Quickshell.execDetached(["systemctl", "poweroff"])
                    })
                }
            }

            // ── Drag handle — grab and push up to close, mirroring the
            // bar's pull-down-to-open gesture (Android notification shade).
            Item {
                id: grabber
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 28
                z: 10

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 8
                    width: 36
                    height: 4
                    radius: Material3.shapeFull
                    color: Material3.outlineVariant
                }

                DragHandler {
                    id: closeDrag
                    target: null
                    property real startY: 0
                    property real _progress: 1

                    onActiveChanged: {
                        if (active) {
                            startY = centroid.position.y
                            _progress = 1
                            shade.dragging = true
                        } else {
                            shade.settle(_progress > 0.4)
                        }
                    }
                    onCentroidChanged: {
                        if (active) {
                            const dy = centroid.position.y - startY
                            _progress = Math.max(0, Math.min(1, 1 + dy / 120))
                            shade.liveProgress = _progress
                        }
                    }
                }
            }

            // Sits last so it paints over the card, and fills it so its scrim
            // covers every control while a question is pending.
            ConfirmDialog {
                id: powerConfirm
                anchors.fill: parent
            }
        }
    }

    // ── Background pollers / status helpers ─────────────────────
    RfkillStatus { id: rfkillStatus }
    Brightness   { id: brightnessProc; screen: shade.screen }

    // Closing the shade cancels any pending confirmation — otherwise the
    // question would still be waiting, mid-answer, the next time it opens.
    onOpenTargetChanged: {
        if (openTarget)
            brightnessProc.refresh()
        else
            powerConfirm.dismiss()
    }
}
