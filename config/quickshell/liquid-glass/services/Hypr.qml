pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Writes to the live Hyprland config.
//
// This setup's Hyprland config is Lua (`hypr/hyprland.lua` + `modules/`), and
// the Lua parser refuses `hyprctl keyword` outright — "keyword can't work with
// non-legacy parsers. Use eval." Every control that used `keyword` was
// therefore a silent no-op. Writes instead go through `hyprctl eval`, running
// the same `hl.config{...}` calls the config files are written in.
//
// Reads are unaffected: `hyprctl getoption -j` still works, and callers keep
// doing that themselves.
Singleton {
    id: root

    // Pending Lua, oldest first. One shared Process runs one command at a
    // time, and reassigning `command` mid-flight drops the running call, so
    // settings written in quick succession would collapse into just the last
    // one. Calls queue here and drain one at a time.
    property var _queue: []

    // Tracked separately from `evalProc.running`, which still reads false on
    // the line after it is set to true — the process only starts once control
    // returns to the event loop, so a synchronous burst of calls would all see
    // an idle Process and overwrite each other.
    property bool _busy: false

    Process {
        id: evalProc
        onExited: { root._busy = false; root._drain() }
    }

    function _drain() {
        if (root._busy || root._queue.length === 0) return
        const next = root._queue[0]
        root._queue = root._queue.slice(1)
        root._busy = true
        evalProc.command = ["hyprctl", "eval", next]
        evalProc.running = true
    }

    // Run one line of Lua in Hyprland's config VM. (Not named `eval` — QML
    // reserves that, and defining it fails the whole module at load time.)
    function runLua(lua) {
        root._queue = root._queue.concat([lua])
        root._drain()
    }

    // Render a JS value as a Lua literal. Numbers stay bare, bools become
    // true/false, everything else is quoted — a numeric *string* is treated as
    // a number, since that's how the getoption round-trip hands values back.
    function _literal(value) {
        if (typeof value === "boolean") return value ? "true" : "false"
        if (typeof value === "number") return String(value)
        if (typeof value === "string" && value !== "" && !isNaN(Number(value)))
            return value
        return '"' + String(value).replace(/(["\\])/g, "\\$1") + '"'
    }

    // Set one option by its `hyprctl getoption` path, e.g.
    //   setOption("input:touchpad:natural_scroll", false)
    //   setOption("general:gaps_in", 6)
    //
    // The path is expanded into the nested table `hl.config` expects. Note the
    // hyphen swap: options are *read* under their config-file spelling
    // (`input:touchpad:tap-to-click`) but the Lua table keys use underscores
    // (`tap_to_click`), and a hyphenated key is rejected as an unknown config
    // key even in bracket form.
    function setOption(path, value) {
        const parts = String(path).split(":").map(p => p.replace(/-/g, "_"))
        if (parts.length === 0) return

        let lua = root._literal(value)
        for (let i = parts.length - 1; i >= 0; i--)
            lua = "{ " + parts[i] + " = " + lua + " }"

        root.runLua("hl.config(" + lua + ")")
    }
}
