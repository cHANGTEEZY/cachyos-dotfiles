import QtQuick
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Hyprland
import Quickshell.Networking
import Quickshell.Services.UPower
import "../components"
import "../notifications"
import "../services"
import "../shade"
import "../themes"
import "home"

// The Control Center's home in editorial themes. Dense rather than airy:
//   - status pills for Wi-Fi, Bluetooth, battery and sound
//   - Appearance (themes, mode, accents) beside the everyday quick controls
//   - System (CPU, memory, network) beside the latest notifications
//   - every other section as a small button
// Everything is visible glass at rest. Card and pill headers open their
// section (see ControlCenter.qml); the filter dims what doesn't match.
// Building blocks live in controlcenter/home/ as files, not inline
// components, so the window hot-reloads cleanly.
Flickable {
    id: root

    property string filterText: ""
    signal opened(string id)

    contentWidth: width
    contentHeight: col.implicitHeight + 32
    clip: true
    boundsBehavior: Flickable.StopAtBounds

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
    readonly property bool btOn: Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.enabled : false
    readonly property var battery: UPower.displayDevice
    readonly property var laptopScreen: {
        for (const s of Quickshell.screens) if (s.name === "eDP-1") return s
        return Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    }

    function shown(label) {
        return filterText === "" || label.toLowerCase().includes(filterText.toLowerCase())
    }

    Brightness { id: brightness; screen: root.laptopScreen }
    Component.onCompleted: brightness.refresh()

    ColumnLayout {
        id: col
        width: Math.min(1040, root.width - 40)
        x: (root.width - width) / 2
        y: 12
        spacing: 12

        // ── Status pills ─────────────────────────────────────────────
        GridLayout {
            Layout.fillWidth: true
            columns: root.width < 700 ? 2 : 4
            columnSpacing: 12
            rowSpacing: 12
            StatPill {
                Layout.fillWidth: true; opacity: root.shown("network wifi") ? 1 : 0.25
                iconName: Networking.wifiEnabled ? "wifi" : "wifi_off"; label: "Wi-Fi"; on: Networking.wifiEnabled
                value: !Networking.wifiEnabled ? "Off" : root.wifiName !== "" ? root.wifiName : "Not connected"
                onTapped: root.opened("network")
            }
            StatPill {
                Layout.fillWidth: true; opacity: root.shown("bluetooth network") ? 1 : 0.25
                iconName: root.btOn ? "bluetooth" : "bluetooth_disabled"; label: "Bluetooth"; on: root.btOn
                value: !root.btOn ? "Off" : root.btName !== "" ? root.btName : "On"
                onTapped: root.opened("network")
            }
            StatPill {
                Layout.fillWidth: true; opacity: root.shown("power battery") ? 1 : 0.25
                iconName: "battery_full"; label: "Battery"
                value: root.battery && root.battery.isPresent
                    ? Math.round(root.battery.percentage * 100) + "%"
                      + (root.battery.state === UPowerDeviceState.Charging ? " · charging" : "")
                    : "AC power"
                onTapped: root.opened("power")
            }
            StatPill {
                Layout.fillWidth: true; opacity: root.shown("sound volume audio") ? 1 : 0.25
                iconName: AudioService.volumeIcon; label: "Sound"; on: !AudioService.muted
                value: Math.round(vol.value * 100) + "% · " + AudioService.label(AudioService.defaultSink)
                onTapped: root.opened("sound")
            }
        }

        // ── Appearance + quick controls ─────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            HomeCard {
                Layout.fillWidth: true
                Layout.preferredWidth: 3
                Layout.alignment: Qt.AlignTop
                Layout.fillHeight: true
                title: "Appearance"; iconName: "palette"; sectionId: "appearance"
                opacity: root.shown("appearance theme colour color dark light font") ? 1 : 0.25
                onOpened: (id) => root.opened(id)

                Flow {
                    id: presetGrid
                    readonly property int columns: Math.max(1, Math.min(3, Math.floor((width + spacing) / (150 + spacing))))
                    width: parent.width
                    spacing: 10
                    readonly property int tileWidth: Math.floor((width - (columns - 1) * spacing) / columns)
                    FolderListModel {
                        id: presetFiles
                        folder: "file://" + Quickshell.shellPath("themes/presets")
                        nameFilters: ["*.json"]
                        showDirs: false
                        sortField: FolderListModel.Name
                    }
                    Repeater {
                        model: {
                            const picks = []
                            for (let i = 0; i < presetFiles.count; ++i) {
                                const name = presetFiles.get(i, "fileBaseName")
                                const entry = { name: name, path: presetFiles.get(i, "filePath") }
                                if (name === Material3.presetId) picks.unshift(entry)
                                else picks.push(entry)
                            }
                            return picks.slice(0, Math.max(1, presetGrid.columns - 1))
                        }
                        delegate: Rectangle {
                            id: pv
                            required property var modelData
                            readonly property string fileBaseName: modelData.name
                            readonly property string filePath: modelData.path
                            property var info: null
                            readonly property var sc: info ? info.dark : null
                            readonly property bool current: fileBaseName === Material3.presetId
                            width: presetGrid.tileWidth
                            height: 92
                            radius: 14
                            color: sc ? sc.surface : "transparent"
                            border.width: current ? 2 : 1
                            border.color: current ? Material3.on.surface : Material3.withAlpha(Material3.on.surface, 0.12)
                            FileView { path: pv.filePath; onLoaded: { try { pv.info = JSON.parse(text()) } catch (e) {} } }
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 22
                                width: parent.width * 0.6; height: 16; radius: 8
                                color: pv.sc ? pv.sc.surfaceContainerHighest : "transparent"
                                Rectangle { x: 8; anchors.verticalCenter: parent.verticalCenter; width: 14; height: 3; radius: 1.5
                                            color: pv.sc ? pv.sc.primary : "transparent" }
                            }
                            Text {
                                anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: 10
                                width: parent.width - 20
                                text: pv.info ? pv.info.name : ""
                                elide: Text.ElideRight
                                color: pv.sc ? pv.sc.on.surface : Material3.on.surface
                                font.family: Material3.fontFamily
                                font.pixelSize: Material3.labelSize + 1
                            }
                            StateLayer { radius: 14; color: Material3.on.surface; onTapped: Material3.applyTheme(pv.fileBaseName) }
                        }
                    }
                    Rectangle {
                        width: presetGrid.tileWidth
                        height: 92
                        radius: 14
                        color: Material3.withAlpha(Material3.on.surface, 0.06)
                        border.color: Material3.withAlpha(Material3.on.surface, 0.15)
                        Text {
                            anchors.centerIn: parent
                            text: "View all (" + presetFiles.count + ")  ›"
                            color: Material3.on.surface
                            font.family: Material3.fontFamily
                            font.pixelSize: Material3.labelSize + 1
                        }
                        StateLayer { radius: 14; color: Material3.on.surface; onTapped: root.opened("appearance") }
                    }
                }
                Row {
                    spacing: 8
                    HomeChip { label: "Light"; iconName: "light_mode"; on: Material3.themeMode === "light"; onTapped: Material3.setThemeMode("light") }
                    HomeChip { label: "Dark"; iconName: "dark_mode"; on: Material3.themeMode === "dark"; onTapped: Material3.setThemeMode("dark") }
                    HomeChip { label: "Auto"; iconName: "schedule"; on: Material3.themeMode === "auto"; onTapped: Material3.setThemeMode("auto") }
                }
                Row {
                    spacing: 8
                    Repeater {
                        model: Material3.accents
                        delegate: Rectangle {
                            required property var modelData
                            width: 26; height: 26; radius: 13
                            color: modelData.color
                            border.width: modelData.key === Material3.accentKey ? 2 : 0
                            border.color: Material3.on.surface
                            StateLayer { radius: 13; color: Material3.on.surface; onTapped: Material3.setAccent(parent.modelData.key) }
                        }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        leftPadding: 6
                        text: Material3.fontFamily
                        color: Material3.on.surfaceVariant
                        font.family: Material3.fontFamily
                        font.pixelSize: Material3.labelSize + 1
                    }
                }
                Item { width: 1; height: 4 }
            }

            HomeCard {
                id: quick
                Layout.fillHeight: true
                Layout.fillWidth: true
                Layout.preferredWidth: 2
                Layout.alignment: Qt.AlignTop
                title: "Quick controls"; iconName: "tune"
                opacity: root.shown("sound volume display brightness power focus night") ? 1 : 0.25

                MSlider {
                    id: vol
                    width: parent.width
                    iconName: AudioService.volumeIcon
                    fillColor: Material3.on.surface
                    maxValue: 1.5
                    onMoved: (v) => AudioService.setDefaultVolume(v)
                    Binding { target: vol; property: "value"; value: AudioService.volume; when: !vol.dragging }
                }
                MSlider {
                    id: bri
                    width: parent.width
                    iconName: "brightness"
                    fillColor: Material3.on.surface
                    onCommitted: (v) => brightness.setBrightness(v)
                    Binding { target: bri; property: "value"; value: brightness.current; when: !bri.dragging }
                }
                Flow {
                    width: parent.width
                    spacing: 8
                    HomeChip { label: "Saver"; iconName: "battery_android_3"; on: PowerProfiles.profile === PowerProfile.PowerSaver; onTapped: PowerProfiles.profile = PowerProfile.PowerSaver }
                    HomeChip { label: "Balanced"; iconName: "speed"; on: PowerProfiles.profile === PowerProfile.Balanced; onTapped: PowerProfiles.profile = PowerProfile.Balanced }
                    HomeChip {
                        visible: PowerProfiles.hasPerformanceProfile
                        label: "Performance"; iconName: "bolt"; on: PowerProfiles.profile === PowerProfile.Performance
                        onTapped: PowerProfiles.profile = PowerProfile.Performance
                    }
                }
                Flow {
                    width: parent.width
                    spacing: 8
                    HomeChip { label: "Focus"; iconName: "dnd"; on: DndStore.active; onTapped: DndStore.setActive(!DndStore.active) }
                    HomeChip { label: "Night light"; iconName: "brightness_low"; on: NightLight.enabled; onTapped: NightLight.setEnabled(!NightLight.enabled) }
                }
                Item { width: 1; height: 4 }
            }
        }

        // ── System + notifications ───────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            HomeCard {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.alignment: Qt.AlignTop
                Layout.fillHeight: true
                title: "System"; iconName: "monitoring"
                opacity: root.shown("system cpu memory ram network btop") ? 1 : 0.25

                Repeater {
                    model: [
                        { label: "CPU", value: SystemStats.cpuLabel, points: SystemStats.cpuHistory, max: 100 },
                        { label: "↓ NET", value: SystemStats.rxLabel, points: SystemStats.rxHistory, max: 1024 },
                    ]
                    delegate: Row {
                        required property var modelData
                        width: parent.width
                        spacing: 10
                        Text { width: 52; anchors.verticalCenter: parent.verticalCenter; text: modelData.label
                               color: Material3.on.surfaceVariant; font.family: Material3.fontFamilyMono; font.pixelSize: Material3.labelSize }
                        Text { width: 82; anchors.verticalCenter: parent.verticalCenter; text: modelData.value
                               color: Material3.on.surface; font.family: Material3.fontFamilyMono; font.pixelSize: Material3.bodySize }
                        Spark { width: parent.width - 154; height: 26; points: modelData.points; max: modelData.max }
                    }
                }
                Row {
                    width: parent.width
                    spacing: 10
                    Text { width: 52; anchors.verticalCenter: parent.verticalCenter; text: "RAM"
                           color: Material3.on.surfaceVariant; font.family: Material3.fontFamilyMono; font.pixelSize: Material3.labelSize }
                    Text { width: 82; anchors.verticalCenter: parent.verticalCenter; text: SystemStats.memLabel
                           color: Material3.on.surface; font.family: Material3.fontFamilyMono; font.pixelSize: Material3.bodySize }
                    Item {
                        width: parent.width - 154; height: 26
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2
                                    color: Material3.withAlpha(Material3.on.surface, 0.1) }
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width * SystemStats.memFraction
                                    height: 4; radius: 2; color: Material3.on.surface }
                    }
                }
                HomeChip { label: "Open btop"; iconName: "monitoring"; onTapped: Quickshell.execDetached(["kitty", "--class", "btop", "-e", "btop"]) }
                Item { width: 1; height: 4 }
            }

            HomeCard {
                id: notes
                Layout.fillHeight: true
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.alignment: Qt.AlignTop
                title: "Notifications"; iconName: DndStore.active ? "notifications_off" : "notifications"; sectionId: "notifications"
                opacity: root.shown("notifications focus") ? 1 : 0.25
                onOpened: (id) => root.opened(id)

                // Control Center is its own process, so the list comes from
                // the shell over IPC (RemoteNotifications).
                Repeater {
                    model: RemoteNotifications.items.slice(0, 4)
                    delegate: NotificationRow {
                        required property var modelData
                        width: parent.width
                        appName: modelData.appName
                        summary: modelData.summary
                        body: modelData.body
                        time: modelData.time
                        urgency: modelData.urgency
                        onActivated: RemoteNotifications.activate(modelData.id)
                        onDismissed: RemoteNotifications.dismiss(modelData.id)
                    }
                }
                Text {
                    visible: RemoteNotifications.items.length > 4
                    text: "and " + (RemoteNotifications.items.length - 4) + " more"
                    color: Material3.on.surfaceVariant
                    font.family: Material3.fontFamily
                    font.pixelSize: 12
                }
                Text {
                    visible: RemoteNotifications.items.length > 0
                    text: "Clear all"
                    color: ccClear.hovered ? Material3.on.surface : Material3.on.surfaceVariant
                    font.family: Material3.fontFamily
                    font.pixelSize: 12
                    HoverHandler { id: ccClear }
                    TapHandler { onTapped: RemoteNotifications.clear() }
                }
                Text {
                    visible: RemoteNotifications.items.length === 0
                    text: "You're all caught up."
                    color: Material3.on.surfaceVariant
                    font.family: Material3.fontFamily
                    font.pixelSize: Material3.bodySize
                }
                Item { width: 1; height: 4 }
            }
        }

        // ── Everything else ──────────────────────────────────────────
        GridLayout {
            Layout.fillWidth: true
            columns: root.width < 700 ? 2 : 4
            columnSpacing: 12
            rowSpacing: 12
            Repeater {
                model: [
                    { id: "display",     icon: "monitor",  label: "Display",     hint: Quickshell.screens.length + " screens · layout" },
                    { id: "sound",       icon: "speaker",  label: "Sound",       hint: "Outputs & inputs" },
                    { id: "network",     icon: "router",   label: "Network",     hint: "Wi-Fi & Bluetooth" },
                    { id: "power",       icon: "power",    label: "Power",       hint: "Profiles & idle" },
                    { id: "keybindings", icon: "keyboard", label: "Keybindings", hint: "Super shortcuts" },
                    { id: "input",       icon: "mouse",    label: "Input",       hint: "Mouse & touchpad" },
                    { id: "workspaces",  icon: "apps",     label: "Workspaces",
                      hint: Hyprland.focusedWorkspace ? "On " + Hyprland.focusedWorkspace.id + " · rules" : "Rules" },
                    { id: "bar",         icon: "tune",     label: "Dock",        hint: "Widgets" },
                ]
                delegate: SectionButton {
                    required property var modelData
                    Layout.fillWidth: true
                    opacity: root.shown(modelData.label + " " + modelData.hint) ? 1 : 0.25
                    iconName: modelData.icon
                    label: modelData.label
                    hint: modelData.hint
                    onTapped: root.opened(modelData.id)
                }
            }
        }
    }
}
