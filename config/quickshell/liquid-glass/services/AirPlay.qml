pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Looks for AirPlay speakers on the network while a view asks for it.
//
// Playing to one is not done here: pw-airplay gives every speaker a PipeWire
// sink, which AudioService lists like any other output. This covers the time
// before that, when pw-airplay is not installed yet or no speaker answers, so
// the Sound menu can say which of the two it is.
Singleton {
    id: root

    // pw-airplay is installed. True until checked, so the menu does not flash
    // the setup row.
    property bool installed: true
    // Names of the speakers that answered, sorted.
    property var speakers: []
    // The first seconds of a search, while an empty list means nothing yet.
    readonly property bool searching: settle.running

    property int _holds: 0
    readonly property bool _active: root._holds > 0

    // Views call these in pairs, like the scans in ConnectivityService.
    function hold() {
        root._holds++
        if (root._holds === 1) {
            root.speakers = []
            settle.restart()
            checkProc.running = true
        }
    }
    function release() {
        root._holds = Math.max(0, root._holds - 1)
        if (root._holds === 0) settle.stop()
    }

    // Installs pw-airplay in a terminal, because it asks for a password.
    function setup() {
        Quickshell.execDetached(["sh", "-c",
            'for t in "$TERMINAL" alacritty kitty foot; do\n'
            + '  [ -n "$t" ] && command -v "$t" >/dev/null 2>&1 && exec "$t" -e "$1" --pause\n'
            + 'done', "sh", Quickshell.shellPath("scripts/setup-airplay.sh")])
    }

    // avahi-browse writes special characters as \DDD, one per UTF-8 byte.
    function _unescape(text) {
        const encoded = text.replace(/%/g, "%25")
            .replace(/\\(\d{3})/g, (m, d) => "%" + Number(d).toString(16).padStart(2, "0"))
            .replace(/\\(.)/g, "$1")
        try { return decodeURIComponent(encoded) } catch (e) { return text }
    }

    // Lines are "=;interface;protocol;name;type;domain;host;address;port;txt"
    // for a speaker that answered and "-;interface;protocol;name;…" for one
    // that left.
    function _read(line) {
        const parts = line.split(";")
        if (parts.length < 4) return
        const name = root._unescape(parts[3])
        const known = root.speakers.indexOf(name) >= 0
        if (parts[0] === "=" && !known) {
            // Macs advertise AirPlay too, and are not speakers.
            if (/"model=i?Mac/.test(line)) return
            root.speakers = [...root.speakers, name].sort((a, b) => a.localeCompare(b))
        } else if (parts[0] === "-" && known) {
            root.speakers = root.speakers.filter(s => s !== name)
        }
    }

    Timer { id: settle; interval: 5000 }

    Process {
        id: checkProc
        command: ["sh", "-c", 'test -x "$HOME/.local/bin/pw-airplayd"']
        onExited: (code) => root.installed = code === 0
    }

    // Keeps listening for as long as it is held, so a speaker that is switched
    // on appears in an open menu.
    Process {
        running: root._active
        command: ["avahi-browse", "-rp", "_airplay._tcp"]
        stdout: SplitParser { onRead: (line) => root._read(line) }
    }
}
