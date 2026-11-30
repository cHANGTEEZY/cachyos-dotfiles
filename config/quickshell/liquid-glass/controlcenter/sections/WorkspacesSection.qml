import QtQuick
import Quickshell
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

    // Persisted to the same barconfig.json the bar watches, so changing it
    // updates the indicator live. Previously this counter only moved a local
    // integer that nothing else ever read.
    property int workspaceCount: 5

    FileView {
        id: barConfigFile
        path: Quickshell.shellPath("barconfig.json")
        // Missing until the first save; defaults apply.
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        adapter: JsonAdapter {
            id: barConfig
            property int workspaceCount: 5
        }
        onLoaded: root.workspaceCount = barConfig.workspaceCount
    }

    function setWorkspaceCount(n) {
        root.workspaceCount = Math.max(1, Math.min(10, n))
        barConfig.workspaceCount = root.workspaceCount
        barConfigFile.writeAdapter()
    }
    property real innerGap: 8
    property real outerGap: 20
    property real borderWidth: 2
    property real rounding: 16

    // Real rules, read out of the Lua config rather than three invented
    // examples. Each `hl.window_rule{ name = ..., match = { ... } }` block
    // contributes one entry; the parse is deliberately shallow — it reports
    // what is configured, it does not try to be a Lua interpreter.
    property var rules: []

    Process {
        id: rulesProc
        command: ["bash", "-c",
            "grep -oP '(?<=name = \")[^\"]+' "
            + Paths.hypr + "/modules/windowrules.lua 2>/dev/null"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                root.rules = text.trim().split("\n").filter(t => t !== "")
            }
        }
    }

    // Pull live values from Hyprland on open, then push edits straight back
    // through the Hypr service — these apply instantly and persist for the
    // session (not written back to hyprland.lua, matching how `hyprctl`
    // live-tweaks normally work).
    function refreshFromHyprland() {
        innerGapProc.running = true
        outerGapProc.running = true
        borderProc.running = true
        roundingProc.running = true
    }

    function setOption(option, value) { Hypr.setOption(option, value) }

    Process {
        id: innerGapProc
        command: ["hyprctl", "getoption", "-j", "general:gaps_in"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const v = JSON.parse(text).css
                    if (v) root.innerGap = parseInt(v.split(" ")[0])
                } catch (e) {}
            }
        }
    }
    Process {
        id: outerGapProc
        command: ["hyprctl", "getoption", "-j", "general:gaps_out"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const v = JSON.parse(text).css
                    if (v) root.outerGap = parseInt(v.split(" ")[0])
                } catch (e) {}
            }
        }
    }
    Process {
        id: borderProc
        command: ["hyprctl", "getoption", "-j", "general:border_size"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.borderWidth = JSON.parse(text).int } catch (e) {}
            }
        }
    }
    Process {
        id: roundingProc
        command: ["hyprctl", "getoption", "-j", "decoration:rounding"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.rounding = JSON.parse(text).int } catch (e) {}
            }
        }
    }

    Component.onCompleted: refreshFromHyprland()

    Column {
        id: col
        x: 24; y: 24
        width: root.width - 48
        spacing: 20

        SectionHeader {
            width: parent.width
            eyebrow: "Hyprland"
            title: "Workspaces"
            description: "Workspace count, gaps, borders and per-app window rules."
        }

        SettingsSection {
            title: "Layout"
            SettingsRow {
                label: "Workspaces shown in the bar"
                description: "Hyprland creates workspaces on demand, so this "
                    + "sets how many the bar's indicator displays per monitor."
                Row {
                    spacing: 10
                    IconButton {
                        iconName: "expand_more"
                        diameter: 32
                        accent: Material3.on.surfaceVariant
                        onClicked: root.setWorkspaceCount(root.workspaceCount - 1)
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.workspaceCount
                        color: Material3.on.surface
                        font.family: Material3.fontFamilyMono
                        font.pixelSize: Material3.titleSize
                        horizontalAlignment: Text.AlignHCenter
                        width: 28
                    }
                    IconButton {
                        iconName: "add"
                        diameter: 32
                        accent: Material3.on.surfaceVariant
                        onClicked: root.setWorkspaceCount(root.workspaceCount + 1)
                    }
                }
            }
        }

        SettingsSection {
            title: "Gaps & borders"
            LabeledSlider {
                width: parent.width
                label: "Inner gaps"
                maxValue: 30
                valueText: Math.round(value) + "px"
                value: root.innerGap
                onMoved: (v) => root.innerGap = v
                onCommitted: (v) => root.setOption("general:gaps_in", Math.round(v))
            }
            LabeledSlider {
                width: parent.width
                label: "Outer gaps"
                maxValue: 40
                valueText: Math.round(value) + "px"
                value: root.outerGap
                onMoved: (v) => root.outerGap = v
                onCommitted: (v) => root.setOption("general:gaps_out", Math.round(v))
            }
            LabeledSlider {
                width: parent.width
                label: "Border width"
                maxValue: 10
                valueText: Math.round(value) + "px"
                value: root.borderWidth
                fillColor: Material3.tertiary
                onMoved: (v) => root.borderWidth = v
                onCommitted: (v) => root.setOption("general:border_size", Math.round(v))
            }
            LabeledSlider {
                width: parent.width
                label: "Rounding"
                maxValue: 25
                valueText: Math.round(value) + "px"
                value: root.rounding
                fillColor: Material3.tertiary
                onMoved: (v) => root.rounding = v
                onCommitted: (v) => root.setOption("decoration:rounding", Math.round(v))
            }
        }

        SettingsSection {
            title: "Window rules"
            Repeater {
                model: root.rules
                delegate: Item {
                    id: ruleRow
                    required property string modelData
                    width: parent.width
                    implicitHeight: 36

                    Surface {
                        anchors.fill: parent
                        radius: Material3.shapeMD
                        restColor: Material3.surfaceContainerHighest

                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            text: ruleRow.modelData
                            color: Material3.on.surface
                            font.family: Material3.fontFamilyMono
                            font.pixelSize: Material3.labelSize
                        }
                    }
                }
            }
            // Window rules are Lua, not a list this pane could meaningfully
            // edit in place, so this opens the file that defines them rather
            // than pretending to a rule editor.
            MButton {
                text: "Edit rules"
                iconName: "edit"
                variant: "tonal"
                onClicked: Quickshell.execDetached(
                    ["xdg-open", Paths.hypr + "/modules/windowrules.lua"])
            }

            Text {
                visible: root.rules.length === 0
                text: "// no window rules found"
                color: Material3.outline
                font.family: Material3.fontFamilyMono
                font.pixelSize: Material3.labelSize
            }
        }
    }
}
