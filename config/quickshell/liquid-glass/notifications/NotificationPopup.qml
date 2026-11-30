import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "../themes"
import "../services"

// Centered M3 toast — one instantiated per screen (mirrors Bar/Shade in
// shell.qml). Listens for new notifications and shows them as a stack of
// cards springing in from the top-center of the screen, each auto-hiding
// after NotificationStore.timeoutFor(urgency): `dismissSeconds` for low and
// normal urgency, persisting for critical. Suppressed
// entirely while DndStore.active — the entry still lands in the Shade list.
PanelWindow {
    id: popup

    property var toasts: []   // [{ entry, id }]

    readonly property real toastWidth: Math.min(420, screen ? screen.width * 0.32 : 420)

    // Sized to just the toast stack — NOT full-screen — so the surface's
    // input region only covers the toasts themselves and never blocks
    // clicks/keyboard to whatever's underneath (a full-screen transparent
    // overlay would otherwise eat all pointer input across the monitor).
    // Placement follows the Notifications section's setting. The layershell
    // anchors decide the edge; `column` handles the horizontal alignment.
    readonly property string placement: NotificationStore.popupPosition

    anchors.top: popup.placement !== "bottom-right"
    anchors.bottom: popup.placement === "bottom-right"
    anchors.right: popup.placement !== "top-center"

    implicitWidth: toastWidth
    implicitHeight: column.implicitHeight + 32

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-notification-popup"
    exclusionMode: ExclusionMode.Ignore

    color: "transparent"
    visible: toasts.length > 0

    Connections {
        target: NotificationStore
        function onPopupRequested(entry) {
            if (DndStore.active) return
            popup.toasts = [...popup.toasts, { entry: entry, id: entry.notification.id }]
        }
    }

    function _dismiss(toastId) {
        popup.toasts = popup.toasts.filter(t => t.id !== toastId)
    }

    Column {
        id: column
        anchors.horizontalCenter: parent.horizontalCenter
        // Stack downward from the top edge, or upward from the bottom one, so
        // the newest toast is always the one nearest the screen edge.
        anchors.top: popup.placement === "bottom-right" ? undefined : parent.top
        anchors.bottom: popup.placement === "bottom-right" ? parent.bottom : undefined
        anchors.topMargin: 16
        anchors.bottomMargin: 16
        spacing: 10

        Repeater {
            model: popup.toasts

            delegate: Item {
                id: toastRoot
                required property var modelData
                width: popup.toastWidth
                implicitHeight: card.implicitHeight

                property real revealProgress: 0
                Component.onCompleted: revealProgress = 1

                opacity: revealProgress
                scale: 0.92 + 0.08 * revealProgress
                anchors.horizontalCenter: parent.horizontalCenter

                Behavior on revealProgress {
                    SpringAnimation {
                        mass: Material3.springMass
                        spring: Material3.springStiffness
                        damping: Material3.springDamping
                    }
                }

                NotificationCard {
                    id: card
                    width: toastRoot.width
                    entry: toastRoot.modelData.entry
                    mode: "popup"
                }

                StateLayer {
                    anchors.fill: card
                    radius: Material3.shapeLG
                    color: "transparent"
                    onTapped: {
                        toastRoot.revealProgress = 0
                        hideTimer.stop()
                        exitTimer.start()
                    }
                }

                Timer {
                    id: hideTimer
                    interval: NotificationStore.timeoutFor(toastRoot.modelData.entry.urgency)
                    running: interval > 0
                    onTriggered: {
                        toastRoot.revealProgress = 0
                        exitTimer.start()
                    }
                }

                // Gives the collapse SpringAnimation time to play before removal.
                Timer {
                    id: exitTimer
                    interval: 320
                    onTriggered: popup._dismiss(toastRoot.modelData.id)
                }
            }
        }
    }
}
