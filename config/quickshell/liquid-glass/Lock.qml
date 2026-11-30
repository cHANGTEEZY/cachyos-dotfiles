import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pam
import "lock"

// The lock screen, run as its own process (scripts/lock.sh), never inside
// the main shell, so reloading the shell can't disturb an active lock.
//
// QS_LOCK_PREVIEW=1 shows it in an ordinary window instead of locking, for
// testing; QS_LOCK_TEST=<text> then submits that text as a password once.
ShellRoot {
    id: root

    property string password: ""
    property string errorText: ""
    readonly property bool busy: pam.active
    readonly property bool preview: Quickshell.env("QS_LOCK_PREVIEW") === "1"

    signal failed()

    function submit() {
        if (root.password === "" || pam.active) return
        root.errorText = ""
        pam.start()
    }

    function fail(message) {
        root.password = ""
        root.errorText = message
        root.failed()
    }

    // Same PAM rules as hyprlock (/etc/pam.d/hyprlock, which includes login).
    PamContext {
        id: pam
        config: "hyprlock"
        onPamMessage: {
            if (pam.responseRequired) pam.respond(root.password)
            else if (pam.messageIsError) root.errorText = pam.message
        }
        onCompleted: result => {
            if (result === PamResult.Success) root.unlock()
            else if (result === PamResult.MaxTries) root.fail("Too many attempts. Wait a few minutes and try again")
            else root.fail("Wrong password")
        }
        onError: err => root.fail("Couldn't check the password")
    }

    function unlock() {
        root.password = ""
        if (root.preview) { root.errorText = "Unlocked (preview)"; return }
        lock.locked = false
        quit.start()
    }
    // Unlocking ends this process.
    Timer {
        id: quit
        interval: 250
        onTriggered: Quickshell.execDetached(["kill", String(Quickshell.processId)])
    }

    WlSessionLock {
        id: lock
        locked: !root.preview
        WlSessionLockSurface {
            id: lockSurface
            color: "black"
            LockSurface {
                anchors.fill: parent
                lockRoot: root
                screenName: lockSurface.screen ? lockSurface.screen.name : ""
            }
        }
    }

    LazyLoader {
        active: root.preview
        FloatingWindow {
            title: "lock-preview"
            implicitWidth: 1280
            implicitHeight: 800
            color: "black"
            LockSurface {
                anchors.fill: parent
                lockRoot: root
                screenName: "DP-1"
            }
        }
    }

    Timer {
        interval: 4500
        running: root.preview && Quickshell.env("QS_LOCK_TEST") !== ""
        onTriggered: { root.password = Quickshell.env("QS_LOCK_TEST"); root.submit() }
    }
}
