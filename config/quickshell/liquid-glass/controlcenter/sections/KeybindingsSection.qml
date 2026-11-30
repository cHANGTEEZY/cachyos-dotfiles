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

    // Parsed out of hypr/modules/binds.lua rather than transcribed by hand —
    // the old list was a static copy that drifted from the real config the
    // moment a bind changed. See scripts/parse-binds.py for why this is a
    // textual parse and not a Lua evaluation.
    property var binds: []

    Process {
        id: bindsProc
        command: ["python3", Quickshell.shellPath("scripts/parse-binds.py")]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.binds = JSON.parse(text) } catch (e) { root.binds = [] }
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
            eyebrow: "Hyprland"
            title: "Keybindings"
            description: "Read live from hypr/modules/binds.lua."
        }

        SettingsSection {
            title: "Bindings"

            Text {
                visible: root.binds.length === 0
                text: "// could not read binds.lua"
                color: Material3.outline
                font.family: Material3.fontFamilyMono
                font.pixelSize: Material3.labelSize
            }

            Repeater {
                model: root.binds

                delegate: Item {
                    id: bindRow
                    required property var modelData
                    width: parent.width
                    implicitHeight: 30

                    Row {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 16

                        Text {
                            width: parent.width * 0.55
                            anchors.verticalCenter: parent.verticalCenter
                            text: bindRow.modelData.action
                            color: Material3.on.surface
                            font.family: Material3.fontFamilyMono
                            font.pixelSize: Material3.bodySize
                            elide: Text.ElideRight
                        }

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 5

                            Repeater {
                                model: bindRow.modelData.keys

                                delegate: KeyChip {
                                    required property string modelData
                                    key: modelData
                                }
                            }
                        }
                    }
                }
            }
        }

    }
}
