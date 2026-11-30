import QtQuick
import Quickshell.Io
import "../../components"
import "../../services"
import "../../themes"
import "../components"

Flickable {
    id: root
    contentWidth: width
    contentHeight: col.implicitHeight + 48
    clip: true

    property real keyRepeatRate: 0.5
    property bool naturalScroll: true
    property bool tapToClick: true
    property real pointerSpeed: 0.5

    // Live-bound to Hyprland's input config — read current values on open,
    // write edits straight back through the Hypr service (same pattern as the
    // Workspaces gaps/borders and Display VRR live-tweaks).
    Process {
        command: ["hyprctl", "getoption", "-j", "input:touchpad:natural_scroll"]
        stdout: StdioCollector { onStreamFinished: { try { root.naturalScroll = JSON.parse(text).bool } catch (e) {} } }
        running: true
    }
    Process {
        command: ["hyprctl", "getoption", "-j", "input:touchpad:tap-to-click"]
        stdout: StdioCollector { onStreamFinished: { try { root.tapToClick = JSON.parse(text).bool } catch (e) {} } }
        running: true
    }
    Process {
        command: ["hyprctl", "getoption", "-j", "input:repeat_rate"]
        stdout: StdioCollector { onStreamFinished: { try { root.keyRepeatRate = Math.min(1, JSON.parse(text).int / 50) } catch (e) {} } }
        running: true
    }
    Process {
        command: ["hyprctl", "getoption", "-j", "input:sensitivity"]
        stdout: StdioCollector { onStreamFinished: { try { root.pointerSpeed = (JSON.parse(text).float + 1) / 2 } catch (e) {} } }
        running: true
    }
    function setOption(option, value) { Hypr.setOption(option, value) }

    // Real devices from `hyprctl devices -j`. This list used to be three
    // hardcoded product names that had nothing to do with the machine.
    property var devices: []

    Process {
        id: devicesProc
        command: ["hyprctl", "devices", "-j"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text)
                    const out = []
                    // Hyprland reports every evdev node as a "keyboard",
                    // including power buttons and lid switches. Filter those
                    // out — they are not things anyone configures here.
                    const skip = /^(power-button|video-bus|sleep-button|lid|.*-switch)/
                    for (const k of (d.keyboards || [])) {
                        if (skip.test(k.name)) continue
                        out.push({ name: k.name, sub: "Keyboard"
                            + (k.layout ? " · " + k.layout : ""), icon: "keyboard" })
                    }
                    for (const m of (d.mice || [])) {
                        const touchpad = /touchpad/i.test(m.name)
                        out.push({
                            name: m.name,
                            sub: touchpad ? "Touchpad" : "Pointer",
                            icon: touchpad ? "touchpad" : "mouse",
                        })
                    }
                    for (const t of (d.touch || []))
                        out.push({ name: t.name, sub: "Touchscreen", icon: "touchpad" })
                    for (const t of (d.tablets || []))
                        out.push({ name: t.name, sub: "Tablet", icon: "edit" })
                    root.devices = out
                } catch (e) {}
            }
        }
    }

    Column {
        id: col
        x: 24; y: 24
        width: root.width - 48
        spacing: 20

        SectionHeader {
            width: parent.width
            eyebrow: "Hardware"
            title: "Input"
            description: "Connected keyboards, mice and touchpads."
        }

        SettingsSection {
            title: "Devices"
            Text {
                visible: root.devices.length === 0
                text: "// no input devices reported"
                color: Material3.outline
                font.family: Material3.fontFamilyMono
                font.pixelSize: Material3.labelSize
            }

            Repeater {
                model: root.devices
                delegate: SettingsRow {
                    id: devRow
                    required property var modelData
                    width: parent.width
                    label: devRow.modelData.name
                    description: devRow.modelData.sub

                    // No per-device "Configure" button: Hyprland configures
                    // input by class (keyboard / touchpad / pointer), not per
                    // device, and the settings that exist are the ones in the
                    // groups below. A button opening nothing was worse than
                    // no button.
                    Icon {
                        name: devRow.modelData.icon
                        size: 18
                        color: Material3.on.surfaceVariant
                    }
                }
            }
        }

        SettingsSection {
            title: "Keyboard"
            LabeledSlider {
                width: parent.width
                label: "Key repeat rate"
                valueText: Math.round(root.keyRepeatRate * 100) + "%"
                value: root.keyRepeatRate
                onMoved: (v) => root.keyRepeatRate = v
                onCommitted: (v) => root.setOption("input:repeat_rate", String(Math.round(v * 50)))
            }
        }

        SettingsSection {
            title: "Pointer"
            SettingsRow {
                label: "Natural scrolling"
                MSwitch {
                    checked: root.naturalScroll
                    onToggled: (c) => { root.naturalScroll = c; root.setOption("input:touchpad:natural_scroll", c ? "true" : "false") }
                }
            }
            SettingsRow {
                label: "Tap to click"
                MSwitch {
                    checked: root.tapToClick
                    onToggled: (c) => { root.tapToClick = c; root.setOption("input:touchpad:tap-to-click", c ? "true" : "false") }
                }
            }
            LabeledSlider {
                width: parent.width
                label: "Pointer speed"
                valueText: Math.round(root.pointerSpeed * 100) + "%"
                value: root.pointerSpeed
                fillColor: Material3.tertiary
                onMoved: (v) => root.pointerSpeed = v
                onCommitted: (v) => root.setOption("input:sensitivity", String((v * 2 - 1).toFixed(2)))
            }
        }
    }
}
