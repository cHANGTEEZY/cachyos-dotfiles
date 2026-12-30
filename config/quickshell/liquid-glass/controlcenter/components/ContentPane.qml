import QtQuick
import "../../themes"
import "../sections"

// Routes to the active section's component based on `currentId`. Each
// section is a self-contained Flickable{Column{...}}; only the active
// one is loaded (Loader swaps `source` so inactive sections don't run).
Item {
    id: root

    property string currentId: ""
    readonly property alias activeItem: loader.item

    readonly property var _sources: ({
        appearance:    "../sections/AppearanceSection.qml",
        display:       "../sections/DisplaySection.qml",
        sound:         "../sections/SoundSection.qml",
        bar:           "../sections/BarSection.qml",
        keybindings:   "../sections/KeybindingsSection.qml",
        input:         "../sections/InputSection.qml",
        workspaces:    "../sections/WorkspacesSection.qml",
        notifications: "../sections/NotificationsSection.qml",
        power:         "../sections/PowerSection.qml",
        network:       "../sections/NetworkSection.qml",
    })

    // Editorial themes: no ground of its own; the page sits straight on the
    // window's frosted glass, with no HUD scanlines.
    Rectangle {
        anchors.fill: parent
        color: Material3.chromeEdges ? "transparent" : Material3.surface

        // Faint horizontal scanlines over the content ground. Drawn as a
        // Repeater of 1px rules on a 4px pitch rather than a tiled image so
        // it scales with the display without shipping an asset; the alpha is
        // deliberately near the floor — it should register as texture, not
        // as stripes competing with the text.
        Repeater {
            model: Material3.reduceMotion || Material3.chromeEdges ? 0 : Math.max(0, Math.ceil(parent.height / 4))

            Rectangle {
                required property int index
                y: index * 4
                width: parent.width
                height: 1
                color: Material3.withAlpha(Material3.primary, 0.022)
            }
        }
    }

    Loader {
        id: loader
        anchors.fill: parent
        source: root._sources[root.currentId] || ""
    }
}
