import QtQuick
import "../themes"

// Single-line text input — used for Wi-Fi passphrases, so it defaults to
// masked entry with a reveal toggle.
//
// Note the containing PanelWindow must have keyboard focus for this to
// receive input: the bar and shade run with `WlrKeyboardFocus.None`, so a
// field placed there would render but never accept a keystroke. The Control
// Center is a normal focusable window, which is why passphrase entry lives
// there and the shade's picker defers to it.
Rectangle {
    id: root

    property alias text: input.text
    property alias echoMode: input.echoMode
    property string placeholder: ""
    property bool masked: true
    property bool revealed: false

    signal accepted()

    implicitWidth: 200
    implicitHeight: 38

    color: Material3.surfaceContainerLowest
    radius: Material3.shapeSM
    border.width: 1
    border.color: input.activeFocus ? Material3.primary : Material3.outlineVariant

    Behavior on border.color {
        ColorAnimation { duration: Material3.durationShort }
    }

    TextInput {
        id: input

        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: root.masked ? 36 : 10
        verticalAlignment: TextInput.AlignVCenter

        color: Material3.on.surface
        font.family: Material3.fontFamilyMono
        font.pixelSize: Material3.bodySize
        selectionColor: Material3.primary
        selectedTextColor: Material3.on.primary
        clip: true

        echoMode: root.masked && !root.revealed ? TextInput.Password : TextInput.Normal
        onAccepted: root.accepted()

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: input.text.length === 0
            text: root.placeholder
            color: Material3.outline
            font.family: Material3.fontFamilyMono
            font.pixelSize: Material3.bodySize
        }
    }

    Icon {
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        visible: root.masked
        name: root.revealed ? "visibility_off" : "visibility"
        size: 18
        color: root.revealed ? Material3.primary : Material3.on.surfaceVariant

        MouseArea {
            anchors.fill: parent
            anchors.margins: -6
            cursorShape: Qt.PointingHandCursor
            onClicked: root.revealed = !root.revealed
        }
    }

    function forceFocus() {
        input.forceActiveFocus()
    }
    function clear() {
        input.text = ""
        root.revealed = false
    }
}
