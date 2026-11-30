import QtQuick
import Quickshell
import Quickshell.Io
import "../../components"
import "../../themes"
import "../components"

Flickable {
    id: root
    contentWidth: width
    contentHeight: col.implicitHeight + 48
    clip: true

    // Shared config — same JSON file `bar/Bar.qml` watches and applies
    // live. We load the bar's *current* state into local stub properties
    // (so this section starts in sync with the bar) and only push edits
    // back to the file when the user clicks "Apply" — which Bar.qml then
    // picks up via its own FileView.watchChanges and reloads from.
    FileView {
        id: configFile
        path: Quickshell.shellPath("barconfig.json")
        // Missing until the first save; defaults apply.
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        adapter: JsonAdapter {
            id: config
            property string position: "top"
            property real height: 40
            property real opacity: 1.0
            property JsonObject modules: JsonObject {
                property bool workspaces: true
                property bool clock: true
                property bool windowTitle: true
                property bool date: true
                property bool statusCluster: true
                property bool cpu: true
            }
        }
        onLoaded: root.syncFromConfig()
    }

    property int positionIndex: 0
    property real heightValue: 40
    property real opacityValue: 1.0

    readonly property var moduleDefs: [
        { key: "workspaces",  label: "Workspaces",   icon: "apps" },
        { key: "clock",       label: "Clock",        icon: "schedule" },
        { key: "windowTitle", label: "Focused window title", icon: "title" },
        { key: "date",        label: "Date",                 icon: "calendar" },
        { key: "statusCluster", label: "Status cluster (network/volume/battery)", icon: "wifi" },
        { key: "cpu",         label: "CPU usage",     icon: "speed" },
    ]
    property var moduleStates: moduleDefs.map(m => true)

    property bool dirty: false

    function syncFromConfig() {
        positionIndex = config.position === "bottom" ? 1 : 0
        heightValue = config.height
        opacityValue = config.opacity
        moduleStates = moduleDefs.map(m => config.modules[m.key])
        dirty = false
    }

    function applyToBar() {
        config.position = root.positionIndex === 1 ? "bottom" : "top"
        config.height = root.heightValue
        config.opacity = root.opacityValue
        for (let i = 0; i < root.moduleDefs.length; i++) {
            config.modules[root.moduleDefs[i].key] = root.moduleStates[i]
        }
        configFile.writeAdapter()
        dirty = false
    }

    Column {
        id: col
        x: 24; y: 24
        width: root.width - 48
        spacing: 20

        SectionHeader {
            width: parent.width
            eyebrow: "Personalization"
            title: "Bar & Widgets"
            description: "Layout, transparency and which modules appear on the bar. Changes apply live to the top bar when you click Apply."
        }

        SettingsSection {
            title: "Layout"
            SettingsRow {
                label: "Position"
                SegmentedButton {
                    options: ["Top", "Bottom"]
                    currentIndex: root.positionIndex
                    onSelected: (i) => { root.positionIndex = i; root.dirty = true }
                }
            }
            LabeledSlider {
                width: parent.width
                label: "Height"
                maxValue: 64
                valueText: Math.round(value) + "px"
                value: root.heightValue
                onMoved: (v) => { root.heightValue = v; root.dirty = true }
            }
            LabeledSlider {
                width: parent.width
                label: "Opacity"
                maxValue: 1.0
                valueText: Math.round(root.opacityValue * 100) + "%"
                value: root.opacityValue
                onMoved: (v) => { root.opacityValue = v; root.dirty = true }
            }
        }

        SettingsSection {
            title: "Modules"
            Repeater {
                model: root.moduleDefs
                delegate: SettingsRow {
                    id: moduleRow
                    required property var modelData
                    required property int index
                    width: parent.width
                    label: moduleRow.modelData.label

                    MSwitch {
                        checked: root.moduleStates[moduleRow.index]
                        onToggled: (c) => {
                            const arr = root.moduleStates.slice()
                            arr[moduleRow.index] = c
                            root.moduleStates = arr
                            root.dirty = true
                        }
                    }
                }
            }
        }

        Row {
            width: parent.width
            spacing: 12
            layoutDirection: Qt.RightToLeft

            MButton {
                text: root.dirty ? "Apply" : "Applied"
                iconName: "check"
                variant: root.dirty ? "filled" : "tonal"
                onClicked: root.applyToBar()
            }
            MButton {
                text: "Revert"
                iconName: "undo"
                variant: "text"
                onClicked: root.syncFromConfig()
            }
        }
    }
}
