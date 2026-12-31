import QtQuick
import Quickshell.Services.Pipewire
import "../../components"
import "../../services"
import "../../themes"
import "../components"

Flickable {
    id: root
    contentWidth: width
    contentHeight: col.implicitHeight + 48
    clip: true

    // Node lists (and the flag-overlap fix they need) live in AudioService,
    // which also owns the PwObjectTracker that makes volumes readable.
    readonly property var sinks: AudioService.sinks
    readonly property var sources: AudioService.sources
    readonly property var streams: AudioService.streams

    readonly property var inputNames: root.sources.map(n => AudioService.label(n))
    readonly property int inputIndex: Math.max(0, root.sources.indexOf(AudioService.defaultSource))


    Column {
        id: col
        x: 24; y: 24
        width: root.width - 48
        spacing: 20

        SectionHeader {
            width: parent.width
            eyebrow: "Hardware"
            title: "Sound"
            description: "Devices, output/input volume, and per-application mixing."
        }

        // Every sink gets its own row and its own volume, rather than a
        // single select plus one master slider. A Bluetooth headset keeps a
        // volume independent of the speakers, and PipeWire remembers it
        // per-device — so a UI that can only drive "the default" cannot set
        // the headset's level at all until it happens to be default.
        SettingsSection {
            title: "Output devices"

            Repeater {
                model: root.sinks

                delegate: Column {
                    id: sinkRow
                    required property var modelData
                    width: parent.width
                    spacing: 2

                    readonly property bool isDefault: modelData === AudioService.defaultSink

                    ConnectionRow {
                        width: parent.width
                        title: AudioService.label(sinkRow.modelData)
                        subtitle: {
                            const kind = AudioService.isAirPlay(sinkRow.modelData) ? "AirPlay"
                                : AudioService.isBluetooth(sinkRow.modelData) ? "Bluetooth" : "Built-in"
                            return sinkRow.isDefault ? kind + " · Default output" : kind
                        }
                        active: sinkRow.isDefault
                        iconName: AudioService.iconFor(sinkRow.modelData)
                        actionLabel: sinkRow.isDefault ? "" : "Use"
                        onPrimary: AudioService.setDefaultSink(sinkRow.modelData)
                    }

                    LabeledSlider {
                        id: sinkSlider
                        width: parent.width
                        label: ""
                        maxValue: 1.5
                        valueText: Math.round(sinkSlider.shownValue * 100) + "%"
                        fillColor: sinkRow.isDefault
                            ? Material3.primary : Material3.on.surfaceVariant
                        onMoved: (v) => AudioService.setVolume(sinkRow.modelData, v)

                        Binding {
                            target: sinkSlider
                            property: "value"
                            value: AudioService.volumeOf(sinkRow.modelData)
                            when: !sinkSlider.dragging
                        }
                    }
                }
            }

            Text {
                visible: root.sinks.length === 0
                text: "No output devices"
                color: Material3.on.surfaceVariant
                font.family: Material3.fontFamilyMono
                font.pixelSize: Material3.labelSize
            }
        }

        SettingsSection {
            title: "Input"
            SettingsRow {
                label: "Input device"
                MSelect {
                    options: root.inputNames.length > 0 ? root.inputNames : ["No input devices"]
                    currentIndex: root.inputIndex
                    onSelected: (i) => AudioService.setDefaultSource(root.sources[i])
                }
            }
        }

        // The master slider that used to live here is gone: it drove
        // `defaultAudioSink`, which is now the very thing the per-device rows
        // above expose directly. Keeping both would give two controls for one
        // value that disagree the moment the default changes.
        SettingsSection {
            title: "Microphone"
            LabeledSlider {
                id: micSlider
                width: parent.width
                label: AudioService.label(AudioService.defaultSource)
                maxValue: 1.5
                valueText: Math.round(micSlider.shownValue * 100) + "%"
                fillColor: Material3.tertiary
                onMoved: (v) => AudioService.setVolume(AudioService.defaultSource, v)

                Binding {
                    target: micSlider
                    property: "value"
                    value: AudioService.volumeOf(AudioService.defaultSource)
                    when: !micSlider.dragging
                }
            }
        }

        SettingsSection {
            title: "App mixer"
            visible: root.streams.length > 0
            Repeater {
                model: root.streams
                delegate: VolBar {
                    id: streamBar
                    required property var modelData
                    width: parent.width
                    label: streamBar.modelData.properties["application.name"] || streamBar.modelData.description || streamBar.modelData.name
                    iconName: "volume_up"
                    value: streamBar.modelData.audio ? streamBar.modelData.audio.volume : 0
                    onMoved: (v) => { if (streamBar.modelData.audio) streamBar.modelData.audio.volume = v }
                }
            }
            Text {
                visible: root.streams.length === 0
                text: "No applications are currently playing audio"
                color: Material3.on.surfaceVariant
                font.family: Material3.fontFamily
                font.pixelSize: Material3.labelSize
            }
        }
    }
}
