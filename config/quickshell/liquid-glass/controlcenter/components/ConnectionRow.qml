import QtQuick
import "../../components"
import "../../themes"

// One entry in a connectivity list: a Wi-Fi network or a Bluetooth device.
//
// Both lists need the same affordances — an identity on the left, a live
// status underneath, a primary verb, and a destructive secondary ("Forget")
// that must not be a stray click away. The action buttons stay hidden until
// the row is hovered or is the active connection, so a long list of networks
// reads as a list rather than a wall of buttons.
Item {
    id: root

    property string title: ""
    property string subtitle: ""
    property bool subtitleIsError: false

    // The connected/current entry, highlighted and always showing actions.
    property bool active: false
    // Mid-transition (associating, pairing) — pulses and blocks re-entry.
    property bool busy: false

    // Wi-Fi rows draw a signal meter; Bluetooth rows draw a glyph instead.
    property int bars: -1
    property string iconName: ""
    property bool showLock: false

    property string actionLabel: ""
    property string secondaryLabel: ""

    signal primary()
    signal secondary()

    implicitHeight: 52

    Rectangle {
        id: bg
        anchors.fill: parent
        radius: Material3.shapeSM
        color: root.active ? Material3.withAlpha(Material3.primary, 0.10)
             : hover.hovered ? Material3.withAlpha(Material3.on.surface, Material3.stateHover)
             : "transparent"

        Behavior on color { ColorAnimation { duration: Material3.durationShort } }

        // Active entries get a lit leading edge — the same "this one is live"
        // cue the bar uses, so the two surfaces read as one system.
        Rectangle {
            width: 2
            height: parent.height - 12
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            color: Material3.primary
            visible: root.active
        }
    }

    HoverHandler { id: hover }

    Row {
        id: identity

        anchors.left: parent.left
        anchors.leftMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        // Stop where the action buttons begin. Without this the Row is as
        // wide as its content and long device names (PipeWire's are very
        // long) run straight off the pane instead of eliding.
        anchors.right: actions.left
        anchors.rightMargin: 12
        spacing: 12

        SignalMeter {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.bars >= 0
            bars: root.bars
            activeColor: root.active ? Material3.primary : Material3.on.surfaceVariant
        }

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.iconName !== ""
            name: root.iconName
            size: 18
            color: root.active ? Material3.primary : Material3.on.surfaceVariant
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            // Whatever the meter/icon left over, minus their spacing.
            width: identity.width - x

            Row {
                width: parent.width
                spacing: 6

                Text {
                    anchors.verticalCenter: parent.verticalCenter

                    // Sized to the text, capped at what's available — not set
                    // to the full available width. Filling the column pushed
                    // the lock that follows it in this Row out to the far
                    // right, stranded halfway across the row from the name it
                    // belongs to. Elide still engages once the cap bites.
                    readonly property real avail:
                        Math.max(0, parent.width - (root.showLock ? 18 : 0))
                    width: Math.min(implicitWidth, avail)
                    elide: Text.ElideRight
                    text: root.title
                    color: root.active ? Material3.primary : Material3.on.surface
                    font.family: Material3.fontFamily
                    font.pixelSize: Material3.bodySize
                    font.weight: root.active ? Font.DemiBold : Font.Normal
                }

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.showLock
                    name: "lock"
                    size: 12
                    color: Material3.on.surfaceVariant
                }
            }

            Text {
                width: parent.width
                elide: Text.ElideRight
                text: root.subtitle
                color: root.subtitleIsError ? Material3.error : Material3.on.surfaceVariant
                font.family: Material3.fontFamilyMono
                font.pixelSize: Material3.labelSize

                // Pulse while a connect/pair is in flight, so the row shows
                // the wait instead of looking like nothing happened.
                SequentialAnimation on opacity {
                    running: root.busy
                    loops: Animation.Infinite
                    NumberAnimation { from: 1.0; to: 0.4; duration: 600 }
                    NumberAnimation { from: 0.4; to: 1.0; duration: 600 }
                }
            }
        }
    }

    Row {
        id: actions

        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6

        opacity: (hover.hovered || root.active) ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Material3.durationShort } }

        MButton {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.secondaryLabel !== ""
            text: root.secondaryLabel
            variant: "text"
            implicitHeight: 32
            onClicked: root.secondary()
        }

        MButton {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.actionLabel !== ""
            text: root.actionLabel
            variant: root.active ? "outlined" : "tonal"
            implicitHeight: 32
            enabled: !root.busy
            onClicked: root.primary()
        }
    }
}
