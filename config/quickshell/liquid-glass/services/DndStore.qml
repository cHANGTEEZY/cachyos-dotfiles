pragma Singleton
import QtQuick
import Quickshell

// Do-Not-Disturb state, owned entirely by the shell now that swaync (and
// its `swaync-client -D/-dn/-df` plumbing) has been retired. There's no
// external daemon to stay in sync with any more — DND is purely a local
// concept that gates whether NotificationPopup shows a toast (the Shade's
// notification list always shows everything regardless).
Singleton {
    id: root

    property bool active: false

    function setActive(value) { root.active = value }
    function toggle() { root.active = !root.active }
}
