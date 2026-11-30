pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Blue-light filter, backed by gammastep.
//
// hyprsunset would be the native choice, but the packaged version requires a
// newer hyprutils than the installed hyprland/hyprlock/hyprpaper stack links
// against, so pulling it in means a full system upgrade. gammastep drives the
// same wlr-gamma-control protocol Hyprland implements and shares no libraries
// with the Hypr stack, so it does the same job with no upgrade.
//
// The process is spawned *detached* rather than as a child Process: whichever
// window turns the filter on (the Control Center, usually) should not take
// the tint down with it when it closes.
Singleton {
    id: root

    property bool enabled: false
    // 0 = neutral daylight, 1 = maximum warmth.
    property real strength: 0.5

    readonly property int neutralTemp: 6500
    readonly property int warmestTemp: 2500

    // gammastep takes a color temperature in kelvin; the UI talks in
    // "strength", which is more meaningful than a kelvin number to anyone
    // not already familiar with white points.
    readonly property int temperature:
        Math.round(root.neutralTemp - (root.neutralTemp - root.warmestTemp) * root.strength)

    // Preferences persist so the toggle reflects the last choice on reopen.
    FileView {
        id: configFile
        path: Quickshell.shellPath("nightlight.json")
        // Missing until the first save; defaults apply.
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        adapter: JsonAdapter {
            id: config
            property bool enabled: false
            property real strength: 0.5
        }
        onLoaded: {
            root.enabled = config.enabled
            root.strength = config.strength
        }
    }

    function _save() {
        config.enabled = root.enabled
        config.strength = root.strength
        configFile.writeAdapter()
    }

    // `pkill` first so repeated applies don't stack instances, each fighting
    // the others for the gamma ramp.
    function apply() {
        if (root.enabled) {
            Quickshell.execDetached(["bash", "-c",
                "pkill -x gammastep; exec gammastep -P -O " + root.temperature + " -m wayland"])
        } else {
            Quickshell.execDetached(["bash", "-c",
                "pkill -x gammastep; hyprctl reload >/dev/null 2>&1 || true"])
        }
        root._save()
    }

    function setEnabled(on) {
        root.enabled = on
        root.apply()
    }
    function setStrength(value) {
        root.strength = Math.max(0, Math.min(1, value))
        // Only re-apply live when the filter is actually on; otherwise this
        // would switch it on as a side effect of moving the slider.
        if (root.enabled) root.apply()
        else root._save()
    }

    // Live check, so the UI reflects a gammastep started outside the shell
    // (or killed from a terminal) instead of trusting its own last write.
    Process {
        id: probe
        command: ["pgrep", "-x", "gammastep"]
        stdout: StdioCollector {
            onStreamFinished: root.enabled = text.trim().length > 0
        }
    }
    Timer {
        interval: 5000
        running: true
        repeat: true
        onTriggered: probe.running = true
    }
    Component.onCompleted: probe.running = true
}
