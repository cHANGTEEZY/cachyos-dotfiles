import QtQuick
import "../services"

// Things the launcher can do that are not applications: lock, sleep, restart
// and so on. They are found by name or keyword like an app, and never listed
// when nothing is typed.
//
// `ask` is the question put in the footer before the action runs; actions
// without one run at once.
QtObject {
    readonly property var all: [
        {
            id: "lock", name: "Lock Screen", detail: "Lock this session",
            iconName: "lock", keywords: ["lock", "screen"],
            run: () => Session.lock()
        },
        {
            id: "sleep", name: "Sleep", detail: "Suspend the computer",
            iconName: "dark_mode", keywords: ["suspend", "standby"],
            run: () => Session.sleep()
        },
        {
            id: "restart", name: "Restart", detail: "Restart the computer",
            iconName: "restart", keywords: ["reboot"],
            ask: "Restart the computer now?", confirmText: "Restart",
            run: () => Session.restart()
        },
        {
            id: "shutdown", name: "Shut Down", detail: "Turn the computer off",
            iconName: "power", keywords: ["shutdown", "poweroff", "power off", "halt"],
            ask: "Shut down the computer now?", confirmText: "Shut Down",
            run: () => Session.shutdown()
        },
        {
            id: "logout", name: "Log Out", detail: "End this session",
            iconName: "logout", keywords: ["logout", "sign out", "exit"],
            ask: "Log out now? Open windows will close.", confirmText: "Log Out",
            run: () => Session.logout()
        },
        {
            id: "settings", name: "System Settings", detail: "Open the shell's settings",
            iconName: "settings", keywords: ["preferences", "control center", "config"],
            run: () => Session.settings()
        }
    ]
}
