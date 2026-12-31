import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.Mpris
import Quickshell.Services.UPower
import "../components"
import "../services"
import "../themes"

// macOS-style menu bar for the liquid-glass theme. It has no background of
// its own: the items sit on the wallpaper, as they do in macOS 26.
// Left: the Apple menu and the workspace switcher. Right: status icons that
// each open their own menu, Spotlight, the control center, and the date,
// which opens the world clock.
Item {
    id: mac

    property var screen
    // Asks the shell to open the launcher, which is shared by every screen.
    signal spotlightRequested()

    // The one popup that is open: "" for none, "apple", "cc", "clock", "homepod", or a
    // status menu: wifi | bluetooth | sound | playing | focus | battery.
    property string panel: ""
    readonly property bool appleOpen: panel === "apple"
    readonly property bool ccOpen: panel === "cc"
    readonly property bool clockOpen: panel === "clock"
    readonly property bool homePodOpen: panel === "homepod"
    readonly property var statusMenus: ["wifi", "bluetooth", "sound", "playing", "focus", "battery"]
    readonly property bool statusOpen: statusMenus.indexOf(panel) >= 0
    // Left edge of the status icon whose menu is open; the menu hangs from it.
    property real menuX: 0

    // How far open each popup is, 0..1. A popup grows out of the bar from
    // the corner under its icon and fades in, and goes back the same way, so
    // its window stays up until this is back at zero.
    property real appleShow: appleOpen ? 1 : 0
    property real ccShow: ccOpen ? 1 : 0
    property real statusShow: statusOpen ? 1 : 0
    Behavior on appleShow { PopupMotion {} }
    Behavior on ccShow { PopupMotion {} }
    Behavior on statusShow { PopupMotion {} }
    // The status menu that is open or was open last: it keeps its content
    // while it fades out.
    property string lastStatus: ""

    component PopupMotion: NumberAnimation {
        duration: Material3.durationMedium
        easing.type: Easing.OutCubic
    }

    function toggle(name) { panel = panel === name ? "" : name }
    function toggleAt(name, item) {
        menuX = item.mapToItem(null, 0, 0).x
        toggle(name)
    }
    onPanelChanged: {
        // Not `statusOpen`: that has not caught up with `panel` yet here.
        if (statusMenus.indexOf(panel) >= 0) lastStatus = panel
        if (panel === "cc") card.refresh()
        if (panel === "apple") appleView = ""
    }

    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery && battery.isPresent
    readonly property bool charging: hasBattery && (battery.state === UPowerDeviceState.Charging
        || battery.state === UPowerDeviceState.PendingCharge)
    readonly property string batteryIcon: charging ? "battery_android_bolt"
        : !hasBattery || battery.percentage >= 0.95 ? "battery_android_full"
        : "battery_android_" + Math.min(6, Math.floor(battery.percentage * 7))

    // "" menu, "about", or a confirm id: logout | restart | shutdown
    property string appleView: ""
    property string hostName: ""
    property string osName: ""
    property string kernelName: ""

    function runApple(id) {
        if (id === "about") {
            appleView = "about"
            if (!aboutProc.running) aboutProc.running = true
            return
        }
        // These run at once; the rest (log out, restart, shut down) ask first.
        const direct = {
            settings: () => Session.settings(),
            forcequit: () => Session.forceQuit(),
            sleep: () => Session.sleep(),
            lock: () => Session.lock()
        }
        if (direct[id]) {
            panel = ""
            direct[id]()
            return
        }
        appleView = id
    }

    function confirmApple() {
        const id = appleView
        panel = ""
        if (id === "logout") Session.logout()
        else if (id === "restart") Session.restart()
        else if (id === "shutdown") Session.shutdown()
    }

    Process {
        id: aboutProc
        command: ["bash", "-c", "printf '%s\\n%s\\n%s\\n' \"$(hostname)\" \"$(. /etc/os-release && echo \"$PRETTY_NAME\")\" \"$(uname -r)\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n")
                mac.hostName = lines[0] || ""
                mac.osName = lines[1] || ""
                mac.kernelName = lines[2] || ""
            }
        }
    }

    // One item in the bar: an icon, a glyph from the text font, or a label.
    // Inline components cannot see this file's ids, so it reports taps
    // through a signal and is told when its menu is open.
    component StatusItem: Item {
        id: item
        property string iconName: ""
        property string glyph: ""
        property string label: ""
        property bool open: false
        signal tapped()

        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        width: itemRow.implicitWidth + (item.label !== "" ? 16 : 12)
        height: 22

        Rectangle {
            anchors.fill: parent
            radius: 6
            color: Wallpaper.barInk
            opacity: item.open ? 0.22 : (itemHover.hovered ? 0.12 : 0)
        }
        Row {
            id: itemRow
            anchors.centerIn: parent
            spacing: 4

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                visible: item.iconName !== ""
                name: item.iconName !== "" ? item.iconName : "circle"
                size: 15
                color: Wallpaper.barInk
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: item.glyph !== ""
                text: item.glyph
                color: Wallpaper.barInk
                font.family: Material3.fontFamily
                font.pixelSize: 15
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: item.label !== ""
                text: item.label
                color: Wallpaper.barInk
                font.family: Material3.fontFamily
                font.pixelSize: 13
                font.weight: Font.Medium
            }
        }
        HoverHandler { id: itemHover }
        TapHandler { onTapped: item.tapped() }
    }

    PanelWindow {
        id: bar
        screen: mac.screen
        anchors.top: true
        anchors.left: true
        anchors.right: true
        implicitHeight: 30
        color: "transparent"
        exclusionMode: ExclusionMode.Auto
        exclusiveZone: 30
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "quickshell-bar"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        // Nothing is drawn behind the items. Their ink follows the wallpaper
        // under the bar (Wallpaper.barInk), and a soft halo of the opposite
        // shade keeps them readable where that wallpaper is uneven.
        Item {
            anchors.fill: parent
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: Wallpaper.brightTop ? "#ffffff" : "#000000"
                shadowOpacity: 0.6
                shadowBlur: 0.35
                shadowVerticalOffset: 1
            }

            Item {
                anchors.left: parent.left
                anchors.right: clockRow.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.leftMargin: 8
                anchors.rightMargin: 16
                clip: true

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 12

                    StatusItem {
                        glyph: "\uf179"
                        open: mac.appleOpen
                        onTapped: mac.toggle("apple")
                    }

                    Workspaces {
                        anchors.verticalCenter: parent.verticalCenter
                        screen: mac.screen
                        tickColor: Material3.withAlpha(Wallpaper.barInk, 0.5)
                    }

                    // Stage Manager. The stacked cards match the strip that
                    // appears on the left while it is on.
                    Item {
                        width: 22
                        height: 22
                        anchors.verticalCenter: parent.verticalCenter

                        Rectangle {
                            anchors.fill: parent
                            radius: 6
                            color: Wallpaper.barInk
                            opacity: StageManager.enabled ? 0.22 : (stageHover.hovered ? 0.12 : 0)
                        }
                        Rectangle {
                            x: 3
                            y: 7
                            width: 8
                            height: 10
                            radius: 2
                            color: "transparent"
                            border.width: 1.4
                            border.color: Wallpaper.barInk
                            opacity: 0.7
                        }
                        Rectangle {
                            x: 9
                            y: 5
                            width: 10
                            height: 12
                            radius: 2
                            color: "transparent"
                            border.width: 1.4
                            border.color: Wallpaper.barInk
                        }
                        HoverHandler { id: stageHover }
                        TapHandler { onTapped: StageManager.toggle() }
                    }
                }
            }

            Row {
                id: clockRow
                anchors.right: parent.right
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2

                // Status menus. Now Playing and Focus show only while they
                // are active, and Battery only on a machine that has one.
                StatusItem {
                    id: playingItem
                    visible: Mpris.players.values.length > 0 || mac.panel === "playing"
                    iconName: "music_note"
                    open: mac.panel === "playing"
                    onTapped: mac.toggleAt("playing", playingItem)
                }
                StatusItem {
                    id: focusItem
                    visible: DndStore.active || mac.panel === "focus"
                    iconName: "dark_mode"
                    open: mac.panel === "focus"
                    onTapped: mac.toggleAt("focus", focusItem)
                }
                StatusItem {
                    id: bluetoothItem
                    iconName: Bluetooth.defaultAdapter && Bluetooth.defaultAdapter.enabled ? "bluetooth" : "bluetooth_disabled"
                    open: mac.panel === "bluetooth"
                    onTapped: mac.toggleAt("bluetooth", bluetoothItem)
                }
                StatusItem {
                    id: soundItem
                    iconName: AudioService.volumeIcon
                    open: mac.panel === "sound"
                    onTapped: mac.toggleAt("sound", soundItem)
                }
                // Shows once a HomePod has been found. The label is the timer
                // that ends next.
                StatusItem {
                    visible: HomePod.known || Timers.timers.length > 0 || Timers.ringing.length > 0
                    iconName: "speaker"
                    label: Timers.ringing.length > 0 ? "Time is up"
                        : Timers.next ? Timers.clock(Timers.leftOf(Timers.next)) : ""
                    open: mac.homePodOpen
                    onTapped: mac.toggle("homepod")
                }
                StatusItem {
                    id: batteryItem
                    visible: mac.hasBattery
                    iconName: mac.batteryIcon
                    label: mac.hasBattery ? Math.round(mac.battery.percentage * 100) + "%" : ""
                    open: mac.panel === "battery"
                    onTapped: mac.toggleAt("battery", batteryItem)
                }
                StatusItem {
                    id: wifiItem
                    iconName: ConnectivityService.wifiAvailable && Networking.wifiEnabled ? "wifi" : "wifi_off"
                    open: mac.panel === "wifi"
                    onTapped: mac.toggleAt("wifi", wifiItem)
                }
                StatusItem {
                    iconName: "search"
                    onTapped: {
                        mac.panel = ""
                        mac.spotlightRequested()
                    }
                }

                Rectangle {
                    width: 28
                    height: 22
                    radius: 6
                    anchors.verticalCenter: parent.verticalCenter
                    color: Material3.withAlpha(Wallpaper.barInk, mac.ccOpen ? 0.22 : ccHover.hovered ? 0.12 : 0)

                    Icon {
                        anchors.centerIn: parent
                        name: "tune"
                        size: 16
                        color: Wallpaper.barInk
                    }
                    HoverHandler { id: ccHover }
                    TapHandler { onTapped: mac.toggle("cc") }
                }

                // The date opens the world clock.
                StatusItem {
                    label: Qt.formatDateTime(menuClock.date, "ddd MMM d  h:mm AP")
                    open: mac.clockOpen
                    onTapped: mac.toggle("clock")
                }
            }
        }

        SystemClock { id: menuClock; precision: SystemClock.Minutes }
    }

    // The control center and the status menus share one window; whichever
    // is open is the one shown.
    PanelWindow {
        id: popup
        screen: mac.screen
        visible: mac.ccShow > 0.01 || mac.statusShow > 0.01
        anchors.top: true
        anchors.left: true
        anchors.right: true
        anchors.bottom: true
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        exclusiveZone: 0
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-shade"
        WlrLayershell.keyboardFocus: popup.visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        MouseArea {
            anchors.fill: parent
            onClicked: mac.panel = ""
        }

        Item {
            id: popupArea
            anchors.fill: parent
            focus: popup.visible
            Keys.onEscapePressed: mac.panel = ""

            ControlCenterCard {
                id: card
                visible: mac.ccShow > 0.01
                enabled: mac.ccOpen
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: bar.implicitHeight + 8
                anchors.rightMargin: 10
                screen: mac.screen
                show: mac.ccShow
                onDismiss: mac.panel = ""
                opacity: mac.ccShow
                scale: 0.94 + 0.06 * mac.ccShow
                transformOrigin: Item.TopRight
            }

            StatusMenu {
                id: statusMenu
                visible: mac.statusShow > 0.01
                enabled: mac.statusOpen
                mode: mac.statusShow > 0.01 ? mac.lastStatus : ""
                // Hangs from its icon, pulled left when it would leave the screen.
                x: Math.max(10, Math.min(mac.menuX, popupArea.width - width - 10))
                y: bar.implicitHeight + 6
                screen: mac.screen
                show: mac.statusShow
                opacity: mac.statusShow
                // Grows out of its icon, wherever along the top edge that is.
                transform: Scale {
                    origin.x: Math.max(0, Math.min(statusMenu.width, mac.menuX + 14 - statusMenu.x))
                    origin.y: 0
                    xScale: 0.94 + 0.06 * mac.statusShow
                    yScale: xScale
                }
                onDismiss: mac.panel = ""
            }
        }
    }

    WorldClockPanel {
        screen: mac.screen
        open: mac.clockOpen
        topOffset: bar.implicitHeight + 8
        onCloseRequested: mac.panel = ""
    }

    HomePodPanel {
        screen: mac.screen
        open: mac.homePodOpen
        topOffset: bar.implicitHeight + 8
        onCloseRequested: mac.panel = ""
    }

    PanelWindow {
        screen: mac.screen
        visible: mac.appleShow > 0.01
        anchors.top: true
        anchors.left: true
        anchors.right: true
        anchors.bottom: true
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        exclusiveZone: 0
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-shade"
        WlrLayershell.keyboardFocus: mac.appleOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        MouseArea {
            anchors.fill: parent
            onClicked: mac.panel = ""
        }

        Item {
            focus: mac.appleOpen
            Keys.onEscapePressed: mac.appleView === "" ? mac.panel = "" : mac.appleView = ""
        }

        Rectangle {
            id: appleCard
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.topMargin: bar.implicitHeight + 6
            anchors.leftMargin: 8
            width: 240
            // As tall as the view it is showing.
            height: mac.appleView === "" ? appleCol.implicitHeight + 16
                : mac.appleView === "about" ? aboutCol.implicitHeight + 32
                : confirmCol.implicitHeight + 32
            radius: Material3.glassRadius(14)
            color: Material3.glassTint
            border.width: 1
            border.color: Material3.glassBorder
            enabled: mac.appleOpen
            opacity: mac.appleShow
            scale: 0.94 + 0.06 * mac.appleShow
            transformOrigin: Item.TopLeft

            Glass { screen: mac.screen; follow: mac.appleShow }

            MouseArea { anchors.fill: parent }

            Column {
                id: appleCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 8
                spacing: 2
                visible: mac.appleView === ""

                Repeater {
                    model: [
                        { id: "about", label: "About This PC" },
                        { id: "sep" },
                        { id: "settings", label: "System Settings\u2026" },
                        { id: "sep2" },
                        { id: "forcequit", label: "Force Quit\u2026" },
                        { id: "sep3" },
                        { id: "sleep", label: "Sleep" },
                        { id: "restart", label: "Restart\u2026" },
                        { id: "shutdown", label: "Shut Down\u2026" },
                        { id: "sep4" },
                        { id: "lock", label: "Lock Screen" },
                        { id: "logout", label: "Log Out\u2026" }
                    ]
                    delegate: Item {
                        required property var modelData
                        width: appleCol.width
                        height: modelData.label ? 28 : 9

                        Rectangle {
                            anchors.fill: parent
                            radius: Material3.glassRadius(6)
                            visible: !!modelData.label
                            color: Material3.glassWash
                            opacity: rowHover.hovered ? 0.1 : 0
                        }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            height: 1
                            visible: !modelData.label
                            color: Material3.glassFill(0.14)
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            visible: !!modelData.label
                            text: modelData.label || ""
                            color: Material3.glassInk
                            font.family: Material3.fontFamily
                            font.pixelSize: 13
                        }
                        HoverHandler { id: rowHover; enabled: !!modelData.label }
                        TapHandler {
                            enabled: !!modelData.label
                            onTapped: mac.runApple(modelData.id)
                        }
                    }
                }
            }

            Column {
                id: aboutCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 16
                spacing: 8
                visible: mac.appleView === "about"

                Text {
                    text: "About This PC"
                    color: Material3.glassInk
                    font.family: Material3.fontFamily
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                }
                Text {
                    width: parent.width
                    text: mac.hostName
                    color: Material3.glassInk
                    font.family: Material3.fontFamily
                    font.pixelSize: 13
                    wrapMode: Text.Wrap
                }
                Text {
                    width: parent.width
                    text: mac.osName
                    color: Material3.glassDim
                    font.family: Material3.fontFamily
                    font.pixelSize: 12
                    wrapMode: Text.Wrap
                }
                Text {
                    width: parent.width
                    text: mac.kernelName !== "" ? "Kernel " + mac.kernelName : ""
                    color: Material3.glassDim
                    font.family: Material3.fontFamily
                    font.pixelSize: 12
                    wrapMode: Text.Wrap
                }
                Text {
                    text: "Back"
                    color: Material3.glassInk
                    font.family: Material3.fontFamily
                    font.pixelSize: 13
                    TapHandler { onTapped: mac.appleView = "" }
                }
            }

            Column {
                id: confirmCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 16
                spacing: 12
                visible: mac.appleView === "logout" || mac.appleView === "restart" || mac.appleView === "shutdown"

                Text {
                    width: parent.width
                    text: mac.appleView === "logout" ? "Log out now?"
                        : mac.appleView === "restart" ? "Restart now?"
                        : "Shut down now?"
                    color: Material3.glassInk
                    font.family: Material3.fontFamily
                    font.pixelSize: 14
                    wrapMode: Text.Wrap
                }
                Row {
                    spacing: 8
                    Rectangle {
                        width: 88
                        height: 28
                        radius: Material3.glassRadius(8)
                        color: Material3.glassFill(0.1)
                        Text {
                            anchors.centerIn: parent
                            text: "Cancel"
                            color: Material3.glassInk
                            font.family: Material3.fontFamily
                            font.pixelSize: 13
                        }
                        TapHandler { onTapped: mac.appleView = "" }
                    }
                    Rectangle {
                        width: 100
                        height: 28
                        radius: Material3.glassRadius(8)
                        color: mac.appleView === "shutdown" || mac.appleView === "restart"
                            ? Material3.error : Material3.glassFill(0.18)
                        Text {
                            anchors.centerIn: parent
                            text: mac.appleView === "logout" ? "Log Out"
                                : mac.appleView === "restart" ? "Restart" : "Shut Down"
                            color: mac.appleView === "logout" ? Material3.glassInk : Material3.on.error
                            font.family: Material3.fontFamily
                            font.pixelSize: 13
                            font.weight: Font.Medium
                        }
                        TapHandler { onTapped: mac.confirmApple() }
                    }
                }
            }

            ChromeEdge { radius: appleCard.radius; restIntensity: 0.4 }
        }
    }
}
