import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "../themes"

// The menu a right click on a dock icon opens, in a glass card above it.
// For an app: Open, Keep in Dock or Remove from Dock, and Quit while it is
// running. For the bin: Open, and Empty Trash, which asks first with Cancel
// selected. The window covers the screen, so a click anywhere else, or
// Escape, closes it.
PanelWindow {
    id: menu

    // The Dock this belongs to; the actions run through it.
    property var dock
    property bool open: false
    // The app, as the dock lists it, or null for the bin.
    property var app: null
    property int trashCount: 0
    // Where the icon is on the screen: its centre, and the capsule's top.
    property real anchorX: 0
    property real anchorY: 0
    signal closeRequested()

    readonly property bool isTrash: app === null
    // Asking before the bin is emptied. `armed` is which button Return
    // presses; it starts on Cancel.
    property bool confirming: false
    property bool armed: false

    // How far open the card is, 0..1. It rises out of the icon and fades
    // in, and the window stays up until it has gone back.
    property real show: open ? 1 : 0
    Behavior on show {
        NumberAnimation { duration: Material3.durationMedium; easing.type: Easing.OutCubic }
    }

    onOpenChanged: {
        if (open) card.forceActiveFocus()
        else {
            confirming = false
            armed = false
        }
    }

    readonly property var items: {
        if (isTrash) {
            const out = [{ id: "open", label: "Open" }]
            if (trashCount > 0) out.push({ id: "sep" }, { id: "empty", label: "Empty Trash\u2026" })
            return out
        }
        const out = [{ id: "open", label: app.running ? "Show" : "Open" }]
        if (app.pinned || app.entryId !== "") {
            out.push({ id: "sep" }, { id: "pin", label: app.pinned ? "Remove from Dock" : "Keep in Dock" })
        }
        if (app.running) out.push({ id: "sep2" }, { id: "quit", label: "Quit" })
        return out
    }

    function run(id) {
        if (id === "empty") {
            confirming = true
            armed = false
            return
        }
        menu.dock.menuAction(id, menu.app)
    }

    function answer(yes) {
        if (yes) menu.dock.menuAction("empty", null)
        else confirming = false
    }

    visible: show > 0.01
    anchors.top: true
    anchors.left: true
    anchors.right: true
    anchors.bottom: true
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-shade"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: menu.closeRequested()
    }

    Rectangle {
        id: card
        width: 220
        height: (menu.confirming ? confirmCol.implicitHeight + 28 : listCol.implicitHeight + 16)
        x: Math.max(8, Math.min(menu.width - width - 8, menu.anchorX - width / 2))
        y: menu.anchorY - height - 12
        radius: Material3.glassRadius(14)
        color: Material3.glassTint
        border.width: 1
        border.color: Material3.glassBorder
        enabled: menu.open
        opacity: menu.show
        scale: 0.94 + 0.06 * menu.show
        transformOrigin: Item.Bottom

        Glass { screen: menu.screen; follow: menu.show }

        // Clicks on the card stay on the card.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
        }

        focus: true
        Keys.onPressed: (event) => {
            const enter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter
            if (event.key === Qt.Key_Escape) {
                if (menu.confirming) menu.confirming = false
                else menu.closeRequested()
            } else if (menu.confirming && enter) {
                menu.answer(menu.armed)
            } else if (menu.confirming && (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab
                    || event.key === Qt.Key_Left || event.key === Qt.Key_Right)) {
                menu.armed = !menu.armed
            } else {
                return
            }
            event.accepted = true
        }

        Column {
            id: listCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 8
            spacing: 2
            visible: !menu.confirming

            Text {
                width: parent.width
                leftPadding: 12
                topPadding: 4
                bottomPadding: 4
                text: menu.isTrash ? "Trash" : (menu.app ? menu.app.name : "")
                elide: Text.ElideRight
                color: Material3.glassDim
                font.family: Material3.fontFamily
                font.pixelSize: 12
                font.weight: Font.Medium
            }

            Repeater {
                model: menu.items
                delegate: Item {
                    required property var modelData
                    width: listCol.width
                    height: modelData.label ? 28 : 9

                    Rectangle {
                        anchors.fill: parent
                        radius: Material3.glassRadius(6)
                        visible: !!modelData.label
                        color: Material3.glassWash
                        opacity: rowHover.hovered ? 0.1 : 0
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        height: 1
                        visible: !modelData.label
                        color: Material3.glassFill(0.14)
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        visible: !!modelData.label
                        text: modelData.label || ""
                        color: Material3.glassInk
                        font.family: Material3.fontFamily
                        font.pixelSize: 13
                    }
                    HoverHandler { id: rowHover; enabled: !!modelData.label }
                    TapHandler {
                        enabled: !!modelData.label
                        onTapped: menu.run(modelData.id)
                    }
                }
            }
        }

        Column {
            id: confirmCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 14
            spacing: 12
            visible: menu.confirming

            Text {
                width: parent.width
                text: "Empty the Trash?"
                color: Material3.glassInk
                font.family: Material3.fontFamily
                font.pixelSize: 14
                font.weight: Font.Medium
            }
            Text {
                width: parent.width
                text: menu.trashCount === 1 ? "The item in it is deleted for good."
                    : "The " + menu.trashCount + " items in it are deleted for good."
                color: Material3.glassDim
                font.family: Material3.fontFamily
                font.pixelSize: 12
                wrapMode: Text.Wrap
            }
            Row {
                spacing: 8
                MenuButton {
                    label: "Cancel"
                    armed: !menu.armed
                    onTapped: menu.answer(false)
                }
                MenuButton {
                    label: "Empty Trash"
                    danger: true
                    armed: menu.armed
                    onTapped: menu.answer(true)
                }
            }
        }
    }

    // A button in the question. `armed` draws the ring Return goes by.
    component MenuButton: Rectangle {
        id: button
        property string label: ""
        property bool danger: false
        property bool armed: false
        signal tapped()

        width: buttonText.implicitWidth + 24
        height: 28
        radius: Material3.glassRadius(8)
        color: danger ? Material3.error : Material3.glassFill(buttonHover.hovered ? 0.16 : 0.1)
        border.width: armed ? 2 : 0
        border.color: Material3.glassFill(0.85)

        Text {
            id: buttonText
            anchors.centerIn: parent
            text: button.label
            color: button.danger ? Material3.on.error : Material3.glassInk
            font.family: Material3.fontFamily
            font.pixelSize: 13
            font.weight: button.danger ? Font.Medium : Font.Normal
        }
        HoverHandler { id: buttonHover }
        TapHandler { onTapped: button.tapped() }
    }
}
