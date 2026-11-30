import QtQuick
import "../../components"
import "../../themes"

// A list that stops growing past `maxHeight` and scrolls inside itself.
//
// For runs whose length is set by the world rather than by the design — Wi-Fi
// scan results, Bluetooth devices — where letting the column grow pushes
// everything after it off the bottom of the pane.
//
// Children are declared directly and stack in a Column, same as
// SettingsSection, so this can be dropped around an existing Repeater without
// touching the delegates.
Item {
    id: root

    default property alias contentData: inner.data

    property real maxHeight: 260
    property real spacing: 16

    // Collapses to nothing when empty so the surrounding column's spacing
    // doesn't leave a gap where the list would be.
    implicitHeight: inner.implicitHeight <= 0
        ? 0 : Math.min(root.maxHeight, inner.implicitHeight)

    readonly property bool scrollable: inner.implicitHeight > root.height + 1

    Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: width
        contentHeight: inner.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        // Only take the wheel when there is actually something to scroll —
        // otherwise a short list swallows the gesture and the pane behind it
        // refuses to move.
        interactive: root.scrollable

        Column {
            id: inner
            width: flick.width
            spacing: root.spacing
        }
    }

    // Slim scroll indicator — without it a clipped list looks like a list
    // that simply ends, and there is no other cue that more rows exist.
    Rectangle {
        anchors.right: parent.right
        width: 2
        radius: 1
        color: Material3.withAlpha(Material3.primary, 0.5)
        visible: root.scrollable

        readonly property real ratio: flick.contentHeight > 0
            ? flick.height / flick.contentHeight : 1

        height: Math.max(24, root.height * ratio)
        y: flick.contentHeight > flick.height
            ? (flick.contentY / (flick.contentHeight - flick.height))
              * (root.height - height)
            : 0

        opacity: flick.moving ? 1 : 0.35
        Behavior on opacity {
            NumberAnimation { duration: Material3.durationShort }
        }
    }

    // Fade the clipped edges into the panel so a row cut mid-height reads as
    // "continues" rather than as a rendering fault.
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 20
        visible: root.scrollable && flick.contentY < flick.contentHeight - flick.height - 1
        gradient: Gradient {
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop {
                position: 1.0
                color: Material3.withAlpha(Material3.surfaceContainerHigh, 0.95)
            }
        }
    }

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 20
        visible: root.scrollable && flick.contentY > 1
        gradient: Gradient {
            GradientStop {
                position: 0.0
                color: Material3.withAlpha(Material3.surfaceContainerHigh, 0.95)
            }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }
}
