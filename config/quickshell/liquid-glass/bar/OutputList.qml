import QtQuick
import "../services"

// Where sound can go: this machine's outputs, then AirPlay speakers. Shared by
// the menu bar's Sound menu and the control center. Looks for speakers for as
// long as it exists, so load it only while it is shown.
Column {
    id: list

    // Setting up AirPlay opens a terminal, which the open popup would cover.
    signal dismiss()

    width: parent ? parent.width : 0

    Component.onCompleted: AirPlay.hold()
    Component.onDestruction: AirPlay.release()

    MenuParts.Section { text: "Output" }

    Repeater {
        model: AudioService.localSinks

        delegate: MenuParts.Entry {
            required property var modelData
            iconName: AudioService.iconFor(modelData)
            label: AudioService.label(modelData)
            lit: modelData === AudioService.defaultSink
            onTapped: AudioService.setDefaultSink(modelData)
        }
    }
    MenuParts.Note {
        visible: AudioService.localSinks.length === 0
        text: "No output devices"
    }

    MenuParts.Separator {}
    MenuParts.Section { text: "AirPlay" }

    Repeater {
        model: AudioService.airPlaySinks

        delegate: MenuParts.Entry {
            required property var modelData
            iconName: AudioService.iconFor(modelData)
            label: AudioService.label(modelData)
            lit: modelData === AudioService.defaultSink
            onTapped: AudioService.setDefaultSink(modelData)
        }
    }
    // Speakers that answered but have no output yet.
    Repeater {
        model: AudioService.airPlaySinks.length === 0 ? AirPlay.speakers : []

        delegate: MenuParts.Entry {
            required property string modelData
            iconName: "speaker"
            label: modelData
            detail: AirPlay.installed ? "Connecting\u2026" : "Needs AirPlay setup"
            onTapped: if (!AirPlay.installed) {
                AirPlay.setup()
                list.dismiss()
            }
        }
    }
    MenuParts.Note {
        visible: AudioService.airPlaySinks.length === 0 && AirPlay.speakers.length === 0
        text: AirPlay.searching ? "Looking for speakers\u2026" : "No speakers on this network"
    }
    MenuParts.Command {
        visible: !AirPlay.installed
        label: "Set Up AirPlay\u2026"
        onTapped: {
            AirPlay.setup()
            list.dismiss()
        }
    }
}
