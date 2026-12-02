pragma Singleton
import Quickshell

// What ends or pauses the session, and the two windows that sit outside the
// shell. One copy, so the Apple menu and the launcher's system actions run
// the same commands.
Singleton {
    function lock() { Quickshell.execDetached([Quickshell.shellPath("scripts/lock.sh")]) }
    function sleep() { Quickshell.execDetached(["systemctl", "suspend"]) }
    function restart() { Quickshell.execDetached(["systemctl", "reboot"]) }
    function shutdown() { Quickshell.execDetached(["systemctl", "poweroff"]) }
    function logout() { Quickshell.execDetached(["hyprctl", "dispatch", "exit"]) }

    // The shell's settings window.
    function settings() {
        Quickshell.execDetached(["qs", "--no-duplicate", "-p", Quickshell.shellPath("ControlCenter.qml")])
    }

    // Hyprland's kill mode: the next window clicked is closed by force.
    function forceQuit() { Quickshell.execDetached(["hyprctl", "kill"]) }
}
