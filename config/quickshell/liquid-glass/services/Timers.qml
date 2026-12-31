pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Kitchen timers that ring on the HomePod.
//
// They are kept here, not on the HomePod: Apple gives other devices no way to
// read or set the ones Siri keeps. They are saved with the time they end, so
// they survive a restart of the shell and stay right across sleep.
Singleton {
    id: root

    // [{ id, label, seconds, endsAt, left }], in the order they end. `endsAt`
    // is in milliseconds, 0 while paused; `left` is what a paused one has.
    property var timers: []
    // The timers that have ended and are ringing: [{ id, label }].
    property var ringing: []

    property double now: Date.now()
    // The next one to end, for the menu bar.
    readonly property var next: root.timers.find(t => t.endsAt > 0) || null

    function leftOf(timer) {
        return Math.max(0, Math.ceil(timer.endsAt > 0 ? (timer.endsAt - root.now) / 1000 : timer.left))
    }

    // 65 → "1:05", 3700 → "1:01:40".
    function clock(seconds) {
        const s = Math.max(0, Math.floor(seconds))
        const two = n => (n < 10 ? "0" : "") + n
        const hours = Math.floor(s / 3600), minutes = Math.floor(s % 3600 / 60)
        return (hours > 0 ? hours + ":" + two(minutes) : minutes) + ":" + two(s % 60)
    }

    // 5400 → "1 hr 30 min".
    function words(seconds) {
        const parts = []
        if (seconds >= 3600) parts.push(Math.floor(seconds / 3600) + " hr")
        if (seconds % 3600 >= 60) parts.push(Math.floor(seconds % 3600 / 60) + " min")
        if (seconds % 60 > 0) parts.push(Math.floor(seconds % 60) + " sec")
        return parts.join(" ")
    }

    // "25", "90s", "1h 10m", "1h30", "10m30", "2:30", each with an optional name after
    // it ("10 pasta") → { seconds, label }, or null. A bare number is minutes.
    function parse(text) {
        let rest = String(text || "").trim()
        let seconds = 0
        const clocked = /^(?:(\d+):)?(\d{1,3}):(\d{2})(?=\s|$)/.exec(rest)
        if (clocked) {
            seconds = Number(clocked[1] || 0) * 3600 + Number(clocked[2]) * 60 + Number(clocked[3])
            rest = rest.slice(clocked[0].length)
        } else {
            const part = /^\s*(\d+(?:\.\d+)?)\s*(hours?|hrs?|h|minutes?|mins?|m|seconds?|secs?|s)(?![a-z])/i
            let match = part.exec(rest), last = ""
            if (!match) {
                match = /^(\d+(?:\.\d+)?)(?=\s|$)/.exec(rest)
                if (!match) return null
                seconds = Number(match[1]) * 60
                rest = rest.slice(match[0].length)
            } else {
                while (match) {
                    last = match[2][0].toLowerCase()
                    seconds += Number(match[1]) * (last === "h" ? 3600 : last === "m" ? 60 : 1)
                    rest = rest.slice(match[0].length)
                    match = part.exec(rest)
                }
                // "1h30" and "10m30": the next unit down, unless a name
                // follows, as in "5m 2 eggs".
                const bare = last === "s" ? null : /^(\d{1,2})(?=\s|$)/.exec(rest) || /^\s*(\d{1,2})$/.exec(rest)
                if (bare) {
                    seconds += Number(bare[1]) * (last === "h" ? 60 : 1)
                    rest = rest.slice(bare[0].length)
                }
            }
        }
        seconds = Math.round(seconds)
        if (seconds < 1 || seconds > 24 * 3600) return null
        return { seconds: seconds, label: rest.trim() }
    }

    // ── Changing them ────────────────────────────────────────────
    function _set(list) {
        root.now = Date.now()
        root.timers = list.slice().sort((a, b) => root._order(a) - root._order(b))
        store.setText(JSON.stringify({ timers: root.timers }, null, 2) + "\n")
    }
    function _order(timer) { return timer.endsAt > 0 ? timer.endsAt : root.now + timer.left * 1000 }

    function start(seconds, label) {
        const now = Date.now()
        root._set(root.timers.concat([{
            id: now + "-" + Math.floor(Math.random() * 1000),
            label: label || "", seconds: seconds, endsAt: now + seconds * 1000, left: 0
        }]))
    }
    function cancel(id) { root._set(root.timers.filter(t => t.id !== id)) }
    function togglePaused(id) {
        const now = Date.now()
        root._set(root.timers.map(t => t.id !== id ? t : Object.assign({}, t, t.endsAt > 0
            ? { endsAt: 0, left: Math.max(1, Math.ceil((t.endsAt - now) / 1000)) }
            : { endsAt: now + t.left * 1000, left: 0 })))
    }

    // ── Ringing ──────────────────────────────────────────────────
    function nameOf(timer) { return timer.label || words(timer.seconds) + " timer" }

    function _check() {
        root.now = Date.now()
        const done = root.timers.filter(t => t.endsAt > 0 && t.endsAt <= root.now)
        if (done.length === 0) return
        root._set(root.timers.filter(t => done.indexOf(t) < 0))
        // One that ended while the computer slept or the shell was down is
        // reported, not rung: a late alarm is only a fright.
        const late = done.filter(t => root.now - t.endsAt > 60000)
        const due = done.filter(t => late.indexOf(t) < 0)
        for (const t of late) {
            Quickshell.execDetached(["notify-send", "-a", "Timers", "--", root.nameOf(t),
                "Ended at " + Qt.formatTime(new Date(t.endsAt), "h:mm AP")])
        }
        if (due.length === 0) return
        root.ringing = root.ringing.concat(due.map(t => ({ id: t.id, label: root.nameOf(t) })))
        chime.rounds = 0
        chime.running = true
        if (notice.running) notice.again = true
        else notice.running = true
    }

    function stopRinging() {
        root.ringing = []
        chime.running = false
        notice.again = false
        // notify-send takes its notification down when interrupted.
        if (notice.running) notice.signal(2)
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.next !== null
        triggeredOnStart: true
        onTriggered: root._check()
    }

    // Rings for about a minute. Falls back to the current output when the
    // HomePod is not there.
    Process {
        id: chime
        property int rounds: 0
        command: ["pw-play"].concat(HomePod.sink ? ["--target", HomePod.sink.name] : [])
            .concat(["/usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga"])
        onExited: {
            if (root.ringing.length === 0) return
            if (++rounds < 10) running = true
            else root.stopRinging()
        }
    }

    Process {
        id: notice
        property bool again: false
        command: ["notify-send", "-a", "Timers", "-u", "critical", "-A", "stop=Stop", "--",
            root.ringing.map(t => t.label).join(", "), "Time is up"]
        stdout: StdioCollector {
            onStreamFinished: if (text.trim() === "stop") root.stopRinging()
        }
        onExited: if (again) { again = false; running = true }
    }

    // ── Saved state ──────────────────────────────────────────────
    FileView {
        id: store
        path: Quickshell.shellPath("timers.json")
        // Missing until the first timer.
        printErrors: false
        onLoaded: {
            let saved = null
            try { saved = JSON.parse(text()) } catch (e) {}
            if (saved && Array.isArray(saved.timers))
                root.timers = saved.timers.filter(t => t && t.id && t.seconds > 0 && (t.endsAt > 0 || t.left > 0))
        }
    }
}
