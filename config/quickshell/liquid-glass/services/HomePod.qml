pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

// The HomePod: whether it is the sound output, its volume, and what it is
// playing.
//
// Two things reach it. Sound goes through its PipeWire sink, which pw-airplay
// provides (see AudioService). Everything else comes from scripts/homepod.py,
// which is connected only while a view holds it.
Singleton {
    id: root

    // ── The speaker ──────────────────────────────────────────────
    // { id, name, address }, found once and then remembered. The id is also
    // the last part of its sink's name.
    property var device: null
    readonly property bool known: root.device !== null
    readonly property string name: root.device ? root.device.name : "HomePod"
    property string model: ""
    property string version: ""

    readonly property var sink: root.known
        ? AudioService.airPlaySinks.find(n => n.name === "airplay2_sink." + root.device.id) || null : null
    readonly property bool isOutput: root.sink !== null && AudioService.defaultSink === root.sink

    // ── The connection ───────────────────────────────────────────
    // pyatv is installed. True until checked, so nothing flashes.
    property bool installed: true
    property bool connected: false
    // The first seconds after opening, while "not connected" means nothing yet.
    readonly property bool connecting: root._active && !root.connected && settle.running

    property var _state: ({})
    property int _holds: 0
    readonly property bool _active: root._holds > 0

    // Views call these in pairs, like the ones in AirPlay.
    function hold() {
        root._holds++
        if (root._holds > 1) return
        settle.restart()
        if (!root.known) root._find()
        checkProc.running = true
    }
    function release() { root._holds = Math.max(0, root._holds - 1) }

    function _send(what, value) {
        if (root.connected) link.write(JSON.stringify({ do: what, value: value }) + "\n")
    }

    // ── Sound output ─────────────────────────────────────────────
    function setOutput(on) {
        if (on) {
            AudioService.setDefaultSink(root.sink)
            return
        }
        const sinks = AudioService.localSinks
        AudioService.setDefaultSink(sinks.find(n => n.name === AudioService.localBefore) || sinks[0])
    }

    // ── Volume ───────────────────────────────────────────────────
    // The sink's volume reaches the HomePod only while something plays, and
    // a change made on the HomePod never reaches the sink. Left alone, the
    // next song would jump to a stale level, so each is copied to the other.
    // The HomePod wins when the connection opens: its level is the real one.
    readonly property real _podVolume: root.connected && root._state.volume >= 0
        ? root._state.volume / 100 : -1
    readonly property real _sinkVolume: root.sink && root.sink.audio ? AudioService.volumeOf(root.sink) : -1
    property real _asked: 0
    readonly property real volume: echo.running ? root._asked
        : root._podVolume >= 0 ? root._podVolume : Math.max(0, Math.min(1, root._sinkVolume))

    function setVolume(value) {
        const level = Math.max(0, Math.min(1, value))
        if (root.sink && root.sink.audio) {
            root.sink.audio.muted = false
            AudioService.setVolume(root.sink, level)
        }
        root._tell(level)
    }
    function _tell(level) {
        // Reports of the levels passed on the way arrive after the last one
        // was set, so the HomePod's own are ignored for a moment.
        root._asked = level
        echo.restart()
        tell.restart()
    }
    // Only where the slider comes to rest. While something plays, the sink
    // already carries the steps in between; sending them this way as well made
    // the two race, and the loser's old level came back to the slider.
    Timer {
        id: tell
        interval: 200
        onTriggered: root._send("volume", Math.round(root._asked * 100))
    }
    function _differ(a, b) { return Math.abs(a - b) > 0.011 }

    on_PodVolumeChanged: if (!echo.running) root._matchSink()
    on_SinkVolumeChanged: {
        const level = Math.min(1, root._sinkVolume)
        // The volume keys and the Sound menu change the sink directly.
        if (level >= 0 && root._podVolume >= 0 && root._differ(level, root._podVolume)) root._tell(level)
    }
    function _matchSink() {
        if (root._podVolume < 0 || root._sinkVolume < 0) return
        if (root._differ(root._podVolume, root._sinkVolume)) AudioService.setVolume(root.sink, root._podVolume)
    }
    Timer { id: echo; interval: 1500; onTriggered: root._matchSink() }

    // ── Now playing ──────────────────────────────────────────────
    // Music from this computer is controlled at its player, which answers at
    // once and knows more than the HomePod does. Music from a phone, or that
    // Siri started, is controlled on the HomePod.
    readonly property bool _remote: root.connected && !!root._state.active && !root._state.here
    readonly property var player: {
        if (root._remote || !root.isOutput) return null
        const players = Mpris.players.values
        return players.find(p => p.isPlaying) || players[0] || null
    }
    readonly property bool playing: root._remote ? !!root._state.playing : !!root.player && root.player.isPlaying
    readonly property bool hasTrack: root._remote || (root.player !== null && root.player.trackTitle !== "")
    readonly property string title: root._remote ? root._state.title || root._state.source || "Playing"
        : root.player ? root.player.trackTitle || "" : ""
    readonly property string artist: root._remote ? root._state.artist || root._state.album || ""
        : root.player ? root.player.trackArtist || "" : ""
    readonly property string source: root._remote ? root._state.source || ""
        : root.player ? root.player.identity || "" : ""
    readonly property string art: root._remote ? (root._state.art ? "file://" + root._state.art : "")
        : root.player ? root.player.trackArtUrl || "" : ""
    readonly property real length: root._remote ? root._state.length || 0
        : root.player && root.player.lengthSupported ? root.player.length : 0
    property real position: 0

    readonly property bool canToggle: root._remote ? !!root._state.canToggle : !!root.player && root.player.canTogglePlaying
    readonly property bool canNext: root._remote ? !!root._state.canNext : !!root.player && root.player.canGoNext
    readonly property bool canPrevious: root._remote ? !!root._state.canPrevious : !!root.player && root.player.canGoPrevious
    readonly property bool canSeek: root.length > 0
        && (root._remote ? !!root._state.canSeek : !!root.player && root.player.canSeek && root.player.positionSupported)
    readonly property bool canShuffle: root._remote ? !!root._state.canShuffle
        : !!root.player && root.player.canControl && root.player.shuffleSupported
    readonly property bool canRepeat: root._remote ? !!root._state.canRepeat
        : !!root.player && root.player.canControl && root.player.loopSupported
    readonly property bool shuffle: root._remote ? !!root._state.shuffle : root.canShuffle && root.player.shuffle
    // "off" | "all" | "track"
    readonly property string repeat: root._remote ? root._state.repeat || "off"
        : !root.canRepeat || root.player.loopState === MprisLoopState.None ? "off"
        : root.player.loopState === MprisLoopState.Track ? "track" : "all"

    function toggle() { root._remote ? root._send("toggle") : root.player && root.player.togglePlaying() }
    function next() { root._remote ? root._send("next") : root.player && root.player.next() }
    function previous() { root._remote ? root._send("previous") : root.player && root.player.previous() }
    function seek(seconds) {
        root.position = seconds
        if (root._remote) root._send("seek", Math.round(seconds))
        else if (root.player) root.player.position = seconds
    }
    function toggleShuffle() {
        if (root._remote) root._send("shuffle", !root.shuffle)
        else if (root.canShuffle) root.player.shuffle = !root.player.shuffle
    }
    function cycleRepeat() {
        const next = root.repeat === "off" ? "all" : root.repeat === "all" ? "track" : "off"
        if (root._remote) root._send("repeat", next)
        else if (root.canRepeat) root.player.loopState = next === "all" ? MprisLoopState.Playlist
            : next === "track" ? MprisLoopState.Track : MprisLoopState.None
    }

    // The HomePod reports a position only when something changes, so the
    // seconds in between are counted from when that report came in.
    property double _reportedAt: 0
    function _updatePosition() {
        if (root._remote) {
            const since = root._state.playing ? (Date.now() - root._reportedAt) / 1000 : 0
            const at = (root._state.position || 0) + since
            root.position = root.length > 0 ? Math.min(at, root.length) : at
        } else {
            root.position = root.player && root.player.positionSupported ? root.player.position : 0
        }
    }
    onTitleChanged: root._updatePosition()
    onPlayerChanged: root._updatePosition()
    Timer {
        interval: 500
        repeat: true
        running: root._active && root.playing
        triggeredOnStart: true
        onTriggered: root._updatePosition()
    }

    // ── Saved state ──────────────────────────────────────────────
    FileView {
        id: store
        path: Quickshell.shellPath("homepod.json")
        // Missing until a HomePod has been found.
        printErrors: false
        onLoaded: root._load(text())
        onLoadFailed: root._load("")
    }
    property bool _loaded: false

    function _load(raw) {
        let saved = null
        try { saved = JSON.parse(raw) } catch (e) {}
        if (saved && saved.device && saved.device.id) root.device = saved.device
        if (saved && saved.localBefore) AudioService.localBefore = saved.localBefore
        root._loaded = true
        root._findIfNew()
    }
    function _save() {
        if (!root._loaded) return
        store.setText(JSON.stringify({ device: root.device, localBefore: AudioService.localBefore }, null, 2) + "\n")
    }
    Connections {
        target: AudioService
        function onLocalBeforeChanged() { root._save() }
        function onAirPlaySinksChanged() { root._findIfNew() }
    }

    // ── Finding it ───────────────────────────────────────────────
    // Looks once whenever an AirPlay speaker turns up and none is known yet.
    function _findIfNew() {
        if (root._loaded && !root.known && AudioService.airPlaySinks.length > 0) root._find()
    }
    function _find() { findProc.running = true }

    function _setDevice(found) {
        if (!found || !found.id) return
        root.device = found
        root._save()
    }

    Process {
        id: findProc
        command: ["python3", Quickshell.shellPath("scripts/homepod.py"), "find"]
        stdout: StdioCollector {
            onStreamFinished: {
                let found = null
                try { found = JSON.parse(text) } catch (e) {}
                root._setDevice(found)
            }
        }
    }

    readonly property string _python: (Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share")
        + "/liquid-glass/homepod/bin/python"

    Process {
        id: checkProc
        command: [root._python, "-c", "import pyatv"]
        onExited: (code) => root.installed = code === 0
    }

    Timer { id: settle; interval: 6000 }

    // ── The helper ───────────────────────────────────────────────
    function _read(line) {
        let message = null
        try { message = JSON.parse(line) } catch (e) { return }
        if (message.type === "state") {
            root._reportedAt = Date.now()
            root._state = message
            root._updatePosition()
        } else if (message.type === "connected") {
            root.model = message.model.replace("Mini", "mini")
            root.version = message.version
            root._state = ({ volume: -1 })
            root.connected = true
        } else if (message.type === "device") {
            root._setDevice(message.device)
        } else if (message.type === "offline") {
            root.connected = false
        } else if (message.type === "failed") {
            console.warn("homepod: " + message.command + ": " + message.reason)
        }
    }

    Process {
        id: link
        // An address learned while it runs is used the next time it starts.
        command: root.known ? [root._python, Quickshell.shellPath("scripts/homepod.py"),
            "run", "--id", root.device.id, "--address", root.device.address] : []
        // Through `command`, so that it is there before the start.
        running: root._active && root.installed && command.length > 0
        stdinEnabled: true
        stdout: SplitParser { onRead: (line) => root._read(line) }
        onRunningChanged: if (!running) root.connected = false
    }
}
