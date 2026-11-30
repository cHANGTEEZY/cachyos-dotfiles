pragma Singleton
import QtQuick
import Quickshell

// State shared between the shell's separate windows.
//
// The spotlight launcher "borrows" the dock capsule: the dock hides its
// capsule while the launcher draws the same glass shape moving to the centre
// of the screen and back. The dock publishes its capsule geometry here so the
// launcher can start and end exactly on it.
Singleton {
    // Name of the screen whose dock capsule the launcher has borrowed, or "".
    property string spotlightScreen: ""

    // Per screen: { w, h, restW, restH, margin } of the dock capsule.
    property var dockCapsules: ({})

    function setDockCapsule(screenName, geo) {
        const next = Object.assign({}, dockCapsules)
        next[screenName] = geo
        dockCapsules = next
    }
}
