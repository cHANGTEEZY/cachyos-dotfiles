import QtQuick
import "../themes"

// Modal confirmation prompt, scoped to whatever it is anchored inside (the
// shade card, a control-center pane) rather than a separate window — it draws
// its own scrim over its parent and swallows every event that reaches it, so
// nothing underneath can be clicked while the question is on screen.
//
// Callers hand it a spec and a callback:
//
//     confirm.ask({
//         title: "Power off",
//         message: "…",
//         confirmText: "Power off",
//         iconName: "power",
//         onConfirm: () => Quickshell.execDetached(["systemctl", "poweroff"])
//     })
//
// Destructive by default: the confirm button is error-coloured and *not*
// focused, so a stray Return dismisses rather than fires.
Item {
    id: root

    property bool opened: false

    property string title: ""
    property string message: ""
    property string confirmText: "Confirm"
    property string cancelText: "Cancel"
    property string iconName: ""
    property color accent: Material3.error

    // Held between ask() and the button press. Cleared on close so a second
    // dialog can never fire the previous one's action.
    property var _action: null

    signal confirmed()
    signal cancelled()

    function ask(opts) {
        root.title = opts.title || ""
        root.message = opts.message || ""
        root.confirmText = opts.confirmText || "Confirm"
        root.cancelText = opts.cancelText || "Cancel"
        root.iconName = opts.iconName || ""
        root.accent = opts.accent || Material3.error
        root._action = opts.onConfirm || null
        root.opened = true
    }

    function accept() {
        const action = root._action
        root.opened = false
        root._action = null
        if (action)
            action()
        root.confirmed()
    }

    function dismiss() {
        if (!root.opened)
            return
        root.opened = false
        root._action = null
        root.cancelled()
    }

    anchors.fill: parent
    visible: opacity > 0.01
    opacity: root.opened ? 1 : 0
    z: 100

    Behavior on opacity {
        NumberAnimation {
            duration: Material3.durationShort
            easing.type: Easing.OutCubic
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Material3.withAlpha(Material3.background, 0.62)
    }

    // Scrim. Also the event sink: `acceptedButtons: Qt.AllButtons` plus
    // hoverEnabled means clicks, hovers and wheel events all stop here
    // instead of reaching the controls behind the dialog.
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        onClicked: root.dismiss()
        onWheel: (wheel) => wheel.accepted = true
    }

    // Escape cancels; Return confirms only after the user has tabbed onto the
    // confirm button, which is deliberately not the default focus.
    Keys.onEscapePressed: root.dismiss()
    focus: root.opened

    // Declared before the panel so the halo stacks underneath it rather than
    // painting its translucent rings over the panel's own fill.
    // Editorial themes drop the HUD styling (glow, brackets, all-caps) for a
    // glass card: round icon badge, sentence-case title, pill buttons.
    readonly property bool editorial: Material3.chromeEdges

    Glow {
        visible: !root.editorial
        anchors.fill: panel
        color: root.accent
        cornerRadius: Material3.shapeMD
        spread: 8
        strength: 0.16
    }

    Rectangle {
        id: panel
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(parent.width - 48, root.editorial ? 380 : 360)
        height: layout.implicitHeight + (root.editorial ? 52 : 44)
        color: root.editorial ? Material3.withAlpha(Material3.surfaceContainerHigh, 0.97) : Material3.surfaceContainerHighest
        radius: root.editorial ? 24 : Material3.shapeMD
        border.width: 1
        // Dimmed so the full-strength corner brackets read as brackets
        // rather than disappearing into an equally-bright outline.
        border.color: root.editorial ? Material3.withAlpha(Material3.on.surface, 0.1) : Material3.withAlpha(root.accent, 0.4)

        ChromeEdge { visible: root.editorial && Material3.chromeEdges; radius: panel.radius; restIntensity: 0.4 }

        // Slides up a few pixels as it fades in, so the prompt reads as
        // arriving rather than blinking into place.
        y: (parent.height - height) / 2 + (root.opened ? 0 : 10)
        Behavior on y {
            enabled: !Material3.reduceMotion
            NumberAnimation {
                duration: Material3.durationShort
                easing.type: Easing.OutCubic
            }
        }

        // Corner brackets, matching the bar's reticle framing.
        Repeater {
            model: root.editorial ? 0 : 4

            Item {
                required property int index
                readonly property bool leftSide: index % 2 === 0
                readonly property bool topSide: index < 2

                width: 12
                height: 12

                anchors.left: leftSide ? parent.left : undefined
                anchors.right: leftSide ? undefined : parent.right
                anchors.top: topSide ? parent.top : undefined
                anchors.bottom: topSide ? undefined : parent.bottom
                anchors.margins: -1

                Rectangle {
                    width: parent.width
                    height: 2
                    color: root.accent
                    anchors.top: topSide ? parent.top : undefined
                    anchors.bottom: topSide ? undefined : parent.bottom
                }
                Rectangle {
                    width: 2
                    height: parent.height
                    color: root.accent
                    anchors.left: leftSide ? parent.left : undefined
                    anchors.right: leftSide ? undefined : parent.right
                }
            }
        }

        Column {
            id: layout
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: root.editorial ? 26 : 22
            spacing: 14

            // Editorial: icon in a round glass badge above a plain title.
            Rectangle {
                visible: root.editorial && root.iconName !== ""
                width: 46; height: 46; radius: 23
                color: Material3.withAlpha(root.accent, 0.14)
                border.width: 1
                border.color: Material3.withAlpha(root.accent, 0.3)
                Icon { anchors.centerIn: parent; name: root.iconName; size: 20; color: root.accent }
            }
            Text {
                visible: root.editorial
                text: root.title
                color: Material3.on.surface
                font.family: Material3.fontFamily
                font.pixelSize: 22
                font.weight: Font.Normal
            }

            Row {
                visible: !root.editorial
                spacing: 10

                Icon {
                    visible: root.iconName !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    name: root.iconName
                    size: 22
                    color: root.accent
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.title.toUpperCase()
                    color: Material3.on.surface
                    font.family: Material3.fontFamilyMono
                    font.pixelSize: Material3.titleSize
                    font.letterSpacing: 1.4
                }
            }

            Text {
                width: parent.width
                text: root.message
                color: Material3.on.surfaceVariant
                font.family: Material3.fontFamily
                font.pixelSize: Material3.bodySize
                wrapMode: Text.WordWrap
                visible: root.message !== ""
            }

            Row {
                anchors.right: parent.right
                spacing: 10

                DialogButton {
                    text: root.cancelText
                    onClicked: root.dismiss()
                }
                DialogButton {
                    text: root.confirmText
                    danger: true
                    accent: root.accent
                    onClicked: root.accept()
                }
            }
        }
    }
}
