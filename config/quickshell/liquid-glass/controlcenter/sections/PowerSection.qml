import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import "../../components"
import "../../services"
import "../../themes"
import "../components"

Flickable {
    id: root
    contentWidth: width
    contentHeight: col.implicitHeight + 48
    clip: true

    readonly property var device: UPower.displayDevice
    readonly property real pct: device && device.percentage ? device.percentage : 0
    readonly property bool charging: device && (device.state === UPowerDeviceState.Charging || device.state === UPowerDeviceState.PendingCharge)
    readonly property bool onBattery: UPower.onBattery

    readonly property string stateLabel: {
        if (!root.device) return "Unknown"
        switch (root.device.state) {
            case UPowerDeviceState.Charging: return "Charging"
            case UPowerDeviceState.Discharging: return "Discharging"
            case UPowerDeviceState.FullyCharged: return "Fully charged"
            default: return "On battery"
        }
    }
    readonly property string timeLabel: {
        if (!root.device) return ""
        const secs = root.charging ? root.device.timeToFull : root.device.timeToEmpty
        if (!secs || secs <= 0) return ""
        const h = Math.floor(secs / 3600)
        const m = Math.round((secs % 3600) / 60)
        return "About " + (h > 0 ? h + "h " : "") + m + "m " + (root.charging ? "until full" : "left")
    }
    readonly property string drawLabel: {
        if (!root.device || !root.device.changeRate) return ""
        return Math.abs(root.device.changeRate).toFixed(1) + " W " + (root.charging ? "charging" : "draw")
    }

    // Live power-profiles-daemon state. `hasPerformanceProfile` is false on
    // hardware without a boost mode, in which case offering the third segment
    // would be a control that silently does nothing.
    readonly property bool hasPerformance: PowerProfiles.hasPerformanceProfile
    readonly property var profileEnums: root.hasPerformance
        ? [PowerProfile.PowerSaver, PowerProfile.Balanced, PowerProfile.Performance]
        : [PowerProfile.PowerSaver, PowerProfile.Balanced]
    readonly property int profileIndex: Math.max(0, root.profileEnums.indexOf(PowerProfiles.profile))
    // ── Idle timeouts (hypridle.conf) ────────────────────────────
    // Listeners are addressed by their on-timeout command, not by position —
    // see scripts/hypridle-timeout.py for why.
    readonly property string idleConf: Paths.hypr + "/hypridle.conf"
    readonly property string idleScript:
        Quickshell.shellPath("scripts/hypridle-timeout.py")

    readonly property var idleLabels: ["1 minute", "5 minutes", "10 minutes",
                                       "15 minutes", "30 minutes", "1 hour"]
    readonly property var idleValues: [60, 300, 600, 900, 1800, 3600]

    property int screenOffSecs: 0
    property int suspendSecs: 0
    property bool idleServiceActive: false

    // Snap an arbitrary configured value to the nearest offered option, so a
    // timeout set by hand outside these presets still displays sensibly.
    function indexForSeconds(secs) {
        let best = 0
        for (let i = 1; i < root.idleValues.length; i++) {
            if (Math.abs(root.idleValues[i] - secs)
                < Math.abs(root.idleValues[best] - secs)) best = i
        }
        return best
    }

    Process { id: idleSetProc }
    function setTimeout(marker, seconds, prop) {
        idleSetProc.command = ["bash", "-c",
            "python3 " + root.idleScript + " set " + root.idleConf
            + " '" + marker + "' " + seconds
            + " && systemctl --user try-restart hypridle"]
        idleSetProc.running = true
        root[prop] = seconds
    }

    Process {
        id: screenOffRead
        command: ["python3", root.idleScript, "get", root.idleConf, "dpms off"]
        stdout: StdioCollector {
            onStreamFinished: root.screenOffSecs = parseInt(text) || 0
        }
    }
    Process {
        id: suspendRead
        command: ["python3", root.idleScript, "get", root.idleConf, "systemctl suspend"]
        stdout: StdioCollector {
            onStreamFinished: root.suspendSecs = parseInt(text) || 0
        }
    }
    Process {
        id: idleStateRead
        command: ["systemctl", "--user", "is-active", "hypridle"]
        stdout: StdioCollector {
            onStreamFinished: root.idleServiceActive = text.trim() === "active"
        }
    }
    Process { id: idleServiceProc }

    function setIdleService(on) {
        // enable/disable as well as start/stop, so the choice survives logout
        // rather than reverting on the next session.
        idleServiceProc.command = ["systemctl", "--user",
            on ? "enable" : "disable", "--now", "hypridle"]
        idleServiceProc.running = true
        root.idleServiceActive = on
    }

    Component.onCompleted: {
        screenOffRead.running = true
        suspendRead.running = true
        idleStateRead.running = true
    }

    Column {
        id: col
        x: 24; y: 24
        width: root.width - 48
        spacing: 20

        SectionHeader {
            width: parent.width
            eyebrow: "Hardware"
            title: "Power"
            description: "Battery status, power profile and idle behavior."
        }

        SettingsSection {
            title: "Battery"
            implicitHeight: batteryRow.implicitHeight + 56

            Row {
                id: batteryRow
                width: parent.width
                spacing: 24

                Item {
                    width: 120; height: 120
                    anchors.verticalCenter: parent.verticalCenter

                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: "transparent"
                        border.width: 8
                        border.color: Material3.surfaceContainerHighest
                    }
                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: "transparent"
                        border.width: 8
                        border.color: root.charging ? Material3.tertiary : Material3.primary
                        opacity: 0.001 + Math.min(1, Math.max(0, root.pct))
                    }
                    Column {
                        anchors.centerIn: parent
                        spacing: 0
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Math.round(root.pct * 100) + "%"
                            color: Material3.on.surface
                            font.family: Material3.fontFamilyMono
                            font.pixelSize: Material3.headlineSize
                            font.weight: Font.Medium
                        }
                        Icon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            name: root.charging ? "battery_charging" : "battery_full"
                            size: 16
                            color: Material3.on.surfaceVariant
                        }
                    }
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    width: parent.width - 120 - parent.spacing

                    Row {
                        spacing: 8
                        Rectangle {
                            radius: Material3.shapeFull
                            color: Material3.secondaryContainer
                            implicitWidth: pillLabel.implicitWidth + 20
                            implicitHeight: 26
                            Text {
                                id: pillLabel
                                anchors.centerIn: parent
                                text: root.onBattery ? "On battery" : "Plugged in"
                                color: Material3.on.secondaryContainer
                                font.family: Material3.fontFamily
                                font.pixelSize: Material3.labelSize
                            }
                        }
                    }
                    Text {
                        text: root.timeLabel !== "" ? root.timeLabel : root.stateLabel
                        color: Material3.on.surface
                        font.family: Material3.fontFamily
                        font.pixelSize: Material3.bodySize
                        font.weight: Font.Medium
                    }
                    Text {
                        visible: root.drawLabel !== ""
                        text: root.stateLabel + " · " + root.drawLabel
                        color: Material3.on.surfaceVariant
                        font.family: Material3.fontFamily
                        font.pixelSize: Material3.labelSize
                    }
                }
            }
        }

        SettingsSection {
            title: "Power profile"
            SettingsRow {
                label: "Profile"
                description: {
                    if (!root.hasPerformance)
                        return "Balance performance against battery life. This machine reports no performance profile."
                    if (PowerProfiles.degradationReason !== PerformanceDegradationReason.None)
                        return "Performance is being held back: "
                            + PerformanceDegradationReason.toString(PowerProfiles.degradationReason)
                    return "Balance performance against battery life."
                }

                SegmentedButton {
                    // Index order must match `root.profileEnums` below — the
                    // segmented control speaks indices, power-profiles-daemon
                    // speaks an enum, and the two are mapped in one place.
                    options: root.hasPerformance
                        ? ["Saver", "Balanced", "Performance"]
                        : ["Saver", "Balanced"]
                    currentIndex: root.profileIndex
                    onSelected: (i) => PowerProfiles.profile = root.profileEnums[i]
                }
            }
        }

        SettingsSection {
            title: "Idle & sleep"

            // These timeouts live in hypridle.conf, which is only obeyed while
            // the hypridle service runs — it ships disabled, so without this
            // switch the two selects below would edit a file nothing reads.
            SettingsRow {
                label: "Idle management"
                description: root.idleServiceActive
                    ? "hypridle is running"
                    : "hypridle is stopped — the timeouts below have no effect"
                MSwitch {
                    checked: root.idleServiceActive
                    onToggled: (c) => root.setIdleService(c)
                }
            }

            SettingsRow {
                label: "Turn off screen after"
                description: "Blanks the display via dpms."
                enabled: root.idleServiceActive
                MSelect {
                    options: root.idleLabels
                    currentIndex: root.indexForSeconds(root.screenOffSecs)
                    onSelected: (i) => root.setTimeout("dpms off", root.idleValues[i],
                                                       "screenOffSecs")
                }
            }

            SettingsRow {
                label: "Suspend after"
                description: "Suspends the machine to RAM."
                enabled: root.idleServiceActive
                MSelect {
                    options: root.idleLabels
                    currentIndex: root.indexForSeconds(root.suspendSecs)
                    onSelected: (i) => root.setTimeout("systemctl suspend",
                                                       root.idleValues[i], "suspendSecs")
                }
            }
        }
    }
}
