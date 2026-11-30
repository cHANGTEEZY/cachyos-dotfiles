import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.Mpris
import Quickshell.Services.UPower
import "../components"
import "../notifications"
import "../services"
import "../shade"
import "../themes"

// The dock's open panel: an asymmetric "editorial grid". A tall clock tile
// anchors the left; connectivity, system load and media fill the right in
// tiles of different sizes; sliders and small toggles run along the bottom.
Item {
    id: root

    property var screen: null
    // True while shown, so the panel can refresh what it shows.
    property bool shown: false

    implicitHeight: col.implicitHeight + 44

    readonly property string wifiName: {
        const devices = Networking.devices ? Networking.devices.values : []
        for (const dev of devices) {
            const nets = dev.networks ? dev.networks.values : []
            for (const n of nets) if (n.connected) return n.name
        }
        return ""
    }
    readonly property string btName: {
        const devices = Bluetooth.devices ? Bluetooth.devices.values : []
        for (const d of devices) if (d.connected) return d.name || d.deviceName
        return ""
    }
    readonly property var player: Mpris.players.values.length > 0 ? Mpris.players.values[0] : null
    readonly property var battery: UPower.displayDevice

    onShownChanged: if (shown) { brightness.refresh(); rfkill.refresh() } else confirm.dismiss()

    RfkillStatus { id: rfkill }
    Brightness { id: brightness; screen: root.screen }
    SystemClock { id: clock; precision: SystemClock.Minutes }

    // Shared type styles.
    component Caption: Text {
        color: Material3.on.surfaceVariant
        font.family: Material3.fontFamilyMono
        font.pixelSize: Material3.labelSize - 1
        font.letterSpacing: 1.4
        font.capitalization: Font.AllUppercase
    }
    component Value: Text {
        color: Material3.on.surface
        font.family: Material3.fontFamily
        font.pixelSize: Material3.bodySize + 1
        elide: Text.ElideRight
    }

    // Small toggle for the footer row.
    component Chip: Rectangle {
        id: chip
        property string iconName
        property string label
        property bool active
        signal tapped()
        implicitWidth: chipRow.implicitWidth + 26
        implicitHeight: 34
        radius: 17
        color: Material3.withAlpha(Material3.on.surface, active ? 0.09 : 0.035)
        Behavior on color { ColorAnimation { duration: Material3.durationMedium } }
        Row {
            id: chipRow
            anchors.centerIn: parent
            spacing: 7
            Icon { name: chip.iconName; size: 16; anchors.verticalCenter: parent.verticalCenter
                   color: chip.active ? Material3.on.surface : Material3.on.surfaceVariant }
            Text { text: chip.label; anchors.verticalCenter: parent.verticalCenter
                   color: chip.active ? Material3.on.surface : Material3.on.surfaceVariant
                   font.family: Material3.fontFamily; font.pixelSize: Material3.labelSize + 1 }
        }
        StateLayer { radius: chip.radius; color: Material3.on.surface; onTapped: chip.tapped() }
        ChromeEdge { radius: chip.radius; restIntensity: 0.32 }
    }

    ColumnLayout {
        id: col
        anchors.fill: parent
        anchors.margins: 22
        spacing: 10

        GridLayout {
            Layout.fillWidth: true
            columns: 4
            rowSpacing: 10
            columnSpacing: 10

            // ── Clock: tall, the anchor of the layout ──────────────
            GlassTile {
                Layout.columnSpan: 2
                Layout.rowSpan: 2
                Layout.fillWidth: true
                Layout.preferredHeight: 186
                interactive: false

                Column {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.margins: 20
                    spacing: 6
                    Text {
                        text: Qt.formatTime(clock.date, "HH:mm")
                        color: Material3.on.surface
                        font.family: Material3.fontFamily
                        font.pixelSize: 68
                        font.weight: Font.Light
                        font.letterSpacing: -2
                    }
                    Caption { text: Qt.formatDate(clock.date, "dddd · d MMMM") }
                    Caption {
                        visible: root.battery && root.battery.isPresent
                        text: root.battery ? Math.round(root.battery.percentage * 100) + "% battery"
                            + (root.battery.state === UPowerDeviceState.Charging ? " · charging" : "") : ""
                    }
                }
                IconButton { edgeRest: 0.32;
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: 12
                    iconName: "settings"
                    diameter: 36
                    accent: Material3.on.surfaceVariant
                    onClicked: Quickshell.execDetached(["qs", "--no-duplicate", "-p", Quickshell.shellPath("ControlCenter.qml")])
                }
            }

            // ── Wi-Fi, with live throughput ────────────────────────
            GlassTile {
                Layout.columnSpan: 2
                Layout.fillWidth: true
                Layout.preferredHeight: 88
                active: Networking.wifiEnabled
                onTapped: Networking.wifiEnabled = !Networking.wifiEnabled

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: 16
                    spacing: 12
                    Icon { name: Networking.wifiEnabled ? "wifi" : "wifi_off"; size: 22; anchors.verticalCenter: parent.verticalCenter }
                    Column {
                        spacing: 3
                        anchors.verticalCenter: parent.verticalCenter
                        Value { text: !Networking.wifiEnabled ? "Wi-Fi off" : root.wifiName !== "" ? root.wifiName : "Wi-Fi" }
                        Caption { text: "↓ " + SystemStats.rxLabel + "   ↑ " + SystemStats.txLabel }
                    }
                }
            }

            GlassTile {
                Layout.fillWidth: true
                Layout.preferredHeight: 88
                readonly property bool on: Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.enabled : false
                active: on
                onTapped: if (Bluetooth.defaultAdapter) Bluetooth.defaultAdapter.enabled = !on
                Column {
                    anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: 14
                    spacing: 3
                    Icon { name: parent.parent.on ? "bluetooth" : "bluetooth_disabled"; size: 20 }
                    Value { text: root.btName !== "" ? root.btName : "Bluetooth"; width: 100 }
                }
            }

            GlassTile {
                Layout.fillWidth: true
                Layout.preferredHeight: 88
                active: DndStore.active
                onTapped: DndStore.setActive(!DndStore.active)
                Column {
                    anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: 14
                    spacing: 3
                    Icon { name: "dnd"; size: 20 }
                    Value { text: "Focus" }
                }
            }

            // ── System: CPU sparkline + memory; opens btop ─────────
            GlassTile {
                Layout.columnSpan: 2
                Layout.fillWidth: true
                Layout.preferredHeight: 104
                onTapped: Quickshell.execDetached(["kitty", "--class", "btop", "-e", "btop"])

                Column {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 8
                    Row {
                        width: parent.width
                        Caption { text: "CPU"; width: 44 }
                        Value { text: SystemStats.cpuLabel; width: 50; font.family: Material3.fontFamilyMono }
                        Canvas {
                            id: spark
                            width: parent.width - 94
                            height: 20
                            property var points: SystemStats.cpuHistory
                            onPointsChanged: requestPaint()
                            onPaint: {
                                const ctx = getContext("2d")
                                ctx.reset()
                                const pts = points
                                if (pts.length < 2) return
                                ctx.strokeStyle = Material3.on.surfaceVariant
                                ctx.lineWidth = 1.2
                                ctx.beginPath()
                                for (let i = 0; i < pts.length; i++) {
                                    const x = i / 29 * width
                                    const y = height - (pts[i] / 100) * (height - 2) - 1
                                    if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y)
                                }
                                ctx.stroke()
                            }
                        }
                    }
                    Row {
                        width: parent.width
                        Caption { text: "RAM"; width: 44 }
                        Value { text: SystemStats.memLabel; width: 74; font.family: Material3.fontFamilyMono }
                        Item {
                            width: parent.width - 118
                            height: 18
                            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 1; color: Material3.outlineVariant }
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width * SystemStats.memFraction
                                height: 3; radius: 1.5
                                color: Material3.on.surface
                                Behavior on width { SpringAnimation { spring: 3; damping: 0.4 } }
                            }
                        }
                    }
                }
            }

            // ── Now playing ────────────────────────────────────────
            GlassTile {
                Layout.columnSpan: 2
                Layout.fillWidth: true
                Layout.preferredHeight: 104
                interactive: false

                Row {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 12
                    ClippingRectangle {
                        width: 76; height: 76; radius: 12
                        anchors.verticalCenter: parent.verticalCenter
                        color: Material3.withAlpha(Material3.on.surface, 0.08)
                        Image {
                            anchors.fill: parent
                            source: root.player ? root.player.trackArtUrl : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            sourceSize.width: 152
                        }
                        Icon { anchors.centerIn: parent; name: "music_note"; size: 26; visible: !root.player || !root.player.trackArtUrl; color: Material3.on.surfaceVariant }
                    }
                    Column {
                        width: parent.width - 88
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4
                        Value { width: parent.width; text: root.player && root.player.trackTitle ? root.player.trackTitle : "Nothing playing" }
                        Caption { width: parent.width; elide: Text.ElideRight; text: root.player ? (root.player.trackArtist || root.player.identity || "") : "" }
                        Row {
                            spacing: 4
                            IconButton { edgeRest: 0.32; iconName: "skip_prev"; diameter: 30; accent: Material3.on.surface; onClicked: root.player && root.player.previous() }
                            IconButton { edgeRest: 0.32;
                                iconName: root.player && root.player.isPlaying ? "pause" : "play"
                                diameter: 30; accent: Material3.on.surface
                                onClicked: root.player && root.player.togglePlaying()
                            }
                            IconButton { edgeRest: 0.32; iconName: "skip_next"; diameter: 30; accent: Material3.on.surface; onClicked: root.player && root.player.next() }
                        }
                    }
                }
            }
        }

        // ── Missed notifications (only when there are some) ────────
        ColumnLayout {
            Layout.fillWidth: true
            Layout.topMargin: 2
            visible: NotificationStore.notifications.length > 0
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "Missed"
                    color: Material3.on.surface
                    font.family: Material3.fontFamily
                    font.pixelSize: 13
                    font.weight: Font.Medium
                }
                Text {
                    text: NotificationStore.notifications.length
                    color: Material3.on.surfaceVariant
                    font.family: Material3.fontFamily
                    font.pixelSize: 13
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: "Clear all"
                    color: clearHover.hovered ? Material3.on.surface : Material3.on.surfaceVariant
                    font.family: Material3.fontFamily
                    font.pixelSize: 12
                    HoverHandler { id: clearHover }
                    TapHandler { onTapped: NotificationStore.clearAll() }
                }
            }
            Repeater {
                model: NotificationStore.notifications.slice(0, 3)
                NotificationRow {
                    required property var modelData
                    Layout.fillWidth: true
                    appName: modelData.appName
                    summary: modelData.summary
                    body: modelData.body
                    time: modelData.time
                    urgency: modelData.urgency
                    onActivated: NotificationStore.activate(modelData)
                    onDismissed: NotificationStore.dismiss(modelData)
                }
            }
            Text {
                visible: NotificationStore.notifications.length > 3
                text: "and " + (NotificationStore.notifications.length - 3) + " more in Control Center"
                color: Material3.on.surfaceVariant
                font.family: Material3.fontFamily
                font.pixelSize: 12
            }
        }

        // ── Sliders, side by side ──────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 24
            MSlider {
                id: volume
                Layout.fillWidth: true
                iconName: AudioService.volumeIcon
                fillColor: Material3.on.surface
                maxValue: 1.5
                onMoved: (v) => AudioService.setDefaultVolume(v)
                Binding { target: volume; property: "value"; value: AudioService.volume; when: !volume.dragging }
            }
            MSlider {
                id: bright
                Layout.fillWidth: true
                iconName: "brightness"
                fillColor: Material3.on.surface
                onCommitted: (v) => brightness.setBrightness(v)
                Binding { target: bright; property: "value"; value: brightness.current; when: !bright.dragging }
            }
        }

        // ── Footer: small toggles, then power ──────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Chip { iconName: Material3.darkMode ? "dark_mode" : "light_mode"; label: "Dark"; active: Material3.darkMode; onTapped: Material3.toggleDark() }
            Chip { iconName: "airplane"; label: "Airplane"; active: rfkill.blocked; onTapped: rfkill.setBlocked(!rfkill.blocked) }
            Chip { iconName: "brightness_low"; label: "Night light"; active: NightLight.enabled; onTapped: NightLight.setEnabled(!NightLight.enabled) }

            Item { Layout.fillWidth: true }

            IconButton { edgeRest: 0.32; iconName: "lock"; diameter: 36; accent: Material3.on.surfaceVariant; onClicked: Quickshell.execDetached([Quickshell.shellPath("scripts/lock.sh")]) }
            IconButton { edgeRest: 0.32;
                iconName: "restart"; diameter: 36; accent: Material3.error
                onClicked: confirm.ask({ title: "Restart", message: "Restart now? Unsaved work in open applications will be lost.",
                                         confirmText: "Restart", iconName: "restart",
                                         onConfirm: () => Quickshell.execDetached(["systemctl", "reboot"]) })
            }
            IconButton { edgeRest: 0.32;
                iconName: "power"; diameter: 36; accent: Material3.error
                onClicked: confirm.ask({ title: "Power off", message: "Shut down now? Unsaved work in open applications will be lost.",
                                         confirmText: "Power off", iconName: "power",
                                         onConfirm: () => Quickshell.execDetached(["systemctl", "poweroff"]) })
            }
        }
    }

    ConfirmDialog { id: confirm; anchors.fill: parent }
}
