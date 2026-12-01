import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Bluetooth
import Quickshell.Networking
import "../components"
import "../services"
import "../shade"
import "../themes"

// macOS-style menu bar for the liquid-glass theme.
// Left: close / minimize / fullscreen for the focused window, then that app
// and the other apps open on this screen. Right: control center and the date.
Item {
    id: mac

    property var screen
    property bool ccOpen: false
    onCcOpenChanged: {
        if (ccOpen) {
            appleOpen = false
            ccBrightness.refresh()
        }
    }
    property bool appleOpen: false
    onAppleOpenChanged: if (appleOpen) { ccOpen = false; appleView = "" }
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
        if (id === "sleep") {
            appleOpen = false
            Quickshell.execDetached(["systemctl", "suspend"])
            return
        }
        if (id === "lock") {
            appleOpen = false
            Quickshell.execDetached([Quickshell.shellPath("scripts/lock.sh")])
            return
        }
        appleView = id
    }

    function confirmApple() {
        const id = appleView
        appleOpen = false
        if (id === "logout")
            Quickshell.execDetached(["hyprctl", "dispatch", "exit"])
        else if (id === "restart")
            Quickshell.execDetached(["systemctl", "reboot"])
        else if (id === "shutdown")
            Quickshell.execDetached(["systemctl", "poweroff"])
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

        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0.09, 0.09, 0.11, 0.82)

            Item {
                anchors.left: parent.left
                anchors.right: clockRow.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.leftMargin: 14
                anchors.rightMargin: 16
                clip: true

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 16

                    Item {
                        id: appleButton
                        width: 28
                        height: 22
                        anchors.verticalCenter: parent.verticalCenter

                        Rectangle {
                            anchors.fill: parent
                            radius: 6
                            color: "#ffffff"
                            opacity: mac.appleOpen ? 0.16 : (appleHover.hovered ? 0.1 : 0)
                        }
                        Text {
                            anchors.centerIn: parent
                            text: "\uf179"
                            color: "#ffffff"
                            font.family: Material3.fontFamily
                            font.pixelSize: 15
                        }
                        HoverHandler { id: appleHover }
                        TapHandler { onTapped: mac.appleOpen = !mac.appleOpen }
                    }

                    Workspaces {
                        anchors.verticalCenter: parent.verticalCenter
                        screen: mac.screen
                    }
                }
            }

            Row {
                id: clockRow
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2

                // The same cluster macOS keeps at the top right. Each glyph
                // opens the control panel; the last one is the panel button.
                Repeater {
                    model: [
                        { icon: Networking.wifiEnabled ? "wifi" : "wifi_off" },
                        { icon: Bluetooth.defaultAdapter && Bluetooth.defaultAdapter.enabled ? "bluetooth" : "bluetooth_disabled" },
                        { icon: DndStore.active ? "dnd" : AudioService.volumeIcon },
                        { icon: NightLight.enabled ? "brightness_low" : "brightness" }
                    ]
                    delegate: Item {
                        required property var modelData
                        width: 26
                        height: 22
                        anchors.verticalCenter: parent.verticalCenter
                        Icon {
                            anchors.centerIn: parent
                            name: modelData.icon
                            size: 15
                            color: "#f5f5f7"
                        }
                        TapHandler { onTapped: mac.ccOpen = !mac.ccOpen }
                    }
                }

                Rectangle {
                    width: 28
                    height: 22
                    radius: 6
                    anchors.verticalCenter: parent.verticalCenter
                    color: mac.ccOpen ? Qt.rgba(1, 1, 1, 0.18) : (ccHover.hovered ? Qt.rgba(1, 1, 1, 0.1) : "transparent")
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, mac.ccOpen ? 0.9 : 0.75)

                    Icon {
                        anchors.centerIn: parent
                        name: "tune"
                        size: 16
                        color: "#ffffff"
                    }
                    HoverHandler { id: ccHover }
                    TapHandler { onTapped: mac.ccOpen = !mac.ccOpen }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    leftPadding: 8
                    text: Qt.formatDateTime(menuClock.date, "ddd MMM d  h:mm AP")
                    color: "#f5f5f7"
                    font.family: Material3.fontFamily
                    font.pixelSize: 13
                    font.weight: Font.Medium
                }
            }
        }

        SystemClock { id: menuClock; precision: SystemClock.Minutes }
    }

    PanelWindow {
        id: popup
        screen: mac.screen
        visible: mac.ccOpen
        anchors.top: true
        anchors.left: true
        anchors.right: true
        anchors.bottom: true
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        exclusiveZone: 0
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-shade"
        WlrLayershell.keyboardFocus: mac.ccOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        MouseArea {
            anchors.fill: parent
            onClicked: mac.ccOpen = false
        }

        Item {
            focus: mac.ccOpen
            Keys.onEscapePressed: mac.ccOpen = false
        }

        Rectangle {
            id: card
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: bar.implicitHeight + 8
            anchors.rightMargin: 10
            width: 360
            height: ccCol.implicitHeight + 28
            radius: 18
            color: Material3.darkMode
                ? Material3.withAlpha(Material3.surfaceContainer, 0.86)
                : Qt.rgba(0.11, 0.11, 0.13, 0.92)
            border.width: 1
            border.color: Material3.withAlpha(Material3.outlineVariant, 0.45)

            MouseArea { anchors.fill: parent }

            Column {
                id: ccCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 14
                spacing: 10

                Grid {
                    width: parent.width
                    columns: 2
                    rowSpacing: 8
                    columnSpacing: 8

                    QuickToggle {
                        width: (parent.width - 8) / 2
                        iconName: Networking.wifiEnabled ? "wifi" : "wifi_off"
                        label: "Wi-Fi"
                        checked: Networking.wifiEnabled
                        onToggled: Networking.wifiEnabled = !Networking.wifiEnabled
                    }
                    QuickToggle {
                        width: (parent.width - 8) / 2
                        iconName: Bluetooth.defaultAdapter && Bluetooth.defaultAdapter.enabled ? "bluetooth" : "bluetooth_disabled"
                        label: "Bluetooth"
                        checked: Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.enabled : false
                        onToggled: {
                            if (Bluetooth.defaultAdapter)
                                Bluetooth.defaultAdapter.enabled = !Bluetooth.defaultAdapter.enabled
                        }
                    }
                    QuickToggle {
                        width: (parent.width - 8) / 2
                        iconName: "dnd"
                        label: "Silent"
                        checked: DndStore.active
                        onToggled: DndStore.setActive(!checked)
                    }
                    QuickToggle {
                        width: (parent.width - 8) / 2
                        iconName: "brightness_low"
                        label: "Night light"
                        checked: NightLight.enabled
                        onToggled: NightLight.setEnabled(!NightLight.enabled)
                    }
                }

                MSlider {
                    id: volSlider
                    width: parent.width
                    iconName: AudioService.volumeIcon
                    maxValue: 2.0
                    onMoved: (v) => AudioService.setDefaultVolume(v)
                    Binding {
                        target: volSlider
                        property: "value"
                        value: AudioService.volume
                        when: !volSlider.dragging
                    }
                }

                MSlider {
                    id: brightSlider
                    width: parent.width
                    iconName: "brightness"
                    fillColor: Material3.tertiary
                    onCommitted: (v) => ccBrightness.setBrightness(v)
                    Binding {
                        target: brightSlider
                        property: "value"
                        value: ccBrightness.current
                        when: !brightSlider.dragging
                    }
                }
            }

            ChromeEdge { radius: card.radius; restIntensity: 0.35 }
        }

        Brightness { id: ccBrightness; screen: mac.screen }
    }

    PanelWindow {
        screen: mac.screen
        visible: mac.appleOpen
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
            onClicked: mac.appleOpen = false
        }

        Item {
            focus: mac.appleOpen
            Keys.onEscapePressed: mac.appleView === "" ? mac.appleOpen = false : mac.appleView = ""
        }

        Rectangle {
            id: appleCard
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.topMargin: bar.implicitHeight + 6
            anchors.leftMargin: 8
            width: 240
            height: appleCol.implicitHeight + 16
            radius: 14
            color: Qt.rgba(0.16, 0.16, 0.18, 0.72)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.18)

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
                        { id: "sleep", label: "Sleep" },
                        { id: "lock", label: "Lock Screen" },
                        { id: "logout", label: "Log Out" },
                        { id: "sep2" },
                        { id: "restart", label: "Restart" },
                        { id: "shutdown", label: "Shut Down" }
                    ]
                    delegate: Item {
                        required property var modelData
                        width: appleCol.width
                        height: modelData.label ? 28 : 9

                        Rectangle {
                            anchors.fill: parent
                            radius: 6
                            visible: !!modelData.label
                            color: "#ffffff"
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
                            color: Qt.rgba(1, 1, 1, 0.14)
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            visible: !!modelData.label
                            text: modelData.label || ""
                            color: "#f5f5f7"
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
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 16
                spacing: 8
                visible: mac.appleView === "about"

                Text {
                    text: "About This PC"
                    color: "#ffffff"
                    font.family: Material3.fontFamily
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                }
                Text {
                    width: parent.width
                    text: mac.hostName
                    color: "#f5f5f7"
                    font.family: Material3.fontFamily
                    font.pixelSize: 13
                    wrapMode: Text.Wrap
                }
                Text {
                    width: parent.width
                    text: mac.osName
                    color: Qt.rgba(1, 1, 1, 0.7)
                    font.family: Material3.fontFamily
                    font.pixelSize: 12
                    wrapMode: Text.Wrap
                }
                Text {
                    width: parent.width
                    text: mac.kernelName !== "" ? "Kernel " + mac.kernelName : ""
                    color: Qt.rgba(1, 1, 1, 0.55)
                    font.family: Material3.fontFamily
                    font.pixelSize: 12
                    wrapMode: Text.Wrap
                }
                Text {
                    text: "Back"
                    color: "#ffffff"
                    font.family: Material3.fontFamily
                    font.pixelSize: 13
                    TapHandler { onTapped: mac.appleView = "" }
                }
            }

            Column {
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
                    color: "#ffffff"
                    font.family: Material3.fontFamily
                    font.pixelSize: 14
                    wrapMode: Text.Wrap
                }
                Row {
                    spacing: 8
                    Rectangle {
                        width: 88
                        height: 28
                        radius: 8
                        color: Qt.rgba(1, 1, 1, 0.1)
                        Text {
                            anchors.centerIn: parent
                            text: "Cancel"
                            color: "#f5f5f7"
                            font.family: Material3.fontFamily
                            font.pixelSize: 13
                        }
                        TapHandler { onTapped: mac.appleView = "" }
                    }
                    Rectangle {
                        width: 100
                        height: 28
                        radius: 8
                        color: mac.appleView === "shutdown" || mac.appleView === "restart"
                            ? "#ff5f57" : Qt.rgba(1, 1, 1, 0.18)
                        Text {
                            anchors.centerIn: parent
                            text: mac.appleView === "logout" ? "Log Out"
                                : mac.appleView === "restart" ? "Restart" : "Shut Down"
                            color: "#ffffff"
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
