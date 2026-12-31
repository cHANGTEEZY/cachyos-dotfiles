pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// Audio outputs, shared by the bar readout, the shade's volume slider and
// the Control Center's Sound section.
//
// The problem this solves: every volume control in the shell used to write
// to `Pipewire.defaultAudioSink` and nothing else. When Bluetooth headphones
// connect, PipeWire adds a *new* sink — but whether it becomes the default is
// up to wireplumber's policy and timing, so the slider would keep driving the
// laptop speakers while the audio played in the headset. Exposing the sink
// list plus an explicit setter makes the target both visible and selectable.
Singleton {
    id: root

    // PwNodeType is a *flag set* whose named combinations overlap:
    // AudioSink == Audio|Sink and AudioSource == Audio|Source, so the
    // tempting `type & AudioSink` is non-zero for a microphone too — they
    // share the Audio bit. Every test here must therefore check that all
    // bits of the composite are present, not merely that some overlap.
    function _is(node, flag) {
        return (node.type & flag) === flag
    }

    readonly property var sinks: {
        const nodes = Pipewire.nodes ? Pipewire.nodes.values : []
        return nodes.filter(n => root._is(n, PwNodeType.AudioSink)
                              && !root._is(n, PwNodeType.Stream))
    }
    // The same outputs split for the Sound menu: speakers on the network, which
    // pw-airplay provides, and everything attached to this machine.
    readonly property var airPlaySinks: root.sinks.filter(n => root.isAirPlay(n))
    readonly property var localSinks: root.sinks.filter(n => !root.isAirPlay(n))
    readonly property var sources: {
        const nodes = Pipewire.nodes ? Pipewire.nodes.values : []
        return nodes.filter(n => root._is(n, PwNodeType.AudioSource)
                              && !root._is(n, PwNodeType.Stream))
    }
    readonly property var streams: {
        const nodes = Pipewire.nodes ? Pipewire.nodes.values : []
        return nodes.filter(n => root._is(n, PwNodeType.AudioOutStream) && n.audio)
    }

    readonly property var defaultSink: Pipewire.defaultAudioSink
    readonly property var defaultSource: Pipewire.defaultAudioSource

    // Full property data (volume, mute, channels) only materializes for nodes
    // bound by a PwObjectTracker, so every sink we might display or drive is
    // tracked here rather than per-view — otherwise a sink's volume reads 0
    // until whichever view happens to own the tracker is instantiated.
    PwObjectTracker {
        objects: [...root.sinks, ...root.sources, ...root.streams]
    }

    readonly property real volume: root.volumeOf(root.defaultSink)
    readonly property bool muted: root.defaultSink && root.defaultSink.audio
        ? root.defaultSink.audio.muted : false

    // PipeWire descriptions carry the whole controller name — e.g. "500 Series
    // Chipset Family On-Package High Definition Audio (HD Audio) Speaker" —
    // which is unreadable in a list and identical across every port on the
    // card. The distinguishing part is the tail, so prefer the nickname and
    // otherwise keep only what follows the controller's parenthesised name.
    function label(node) {
        if (!node) return "No output"
        const nick = node.nickname || ""
        if (nick !== "" && nick.length <= 40) return nick

        let d = node.description || node.name || "Unknown"
        const paren = d.lastIndexOf(") ")
        if (paren >= 0 && paren + 2 < d.length) d = d.substring(paren + 2)
        return d
    }

    // Best-effort device class from PipeWire's metadata. `device.icon-name`
    // follows the freedesktop naming spec when the device provides it; the
    // bus/form-factor properties are the fallback for the ones that don't.
    function iconFor(node) {
        if (!node || root.isAirPlay(node)) return "speaker"
        const p = node.properties || ({})
        const hint = ((p["device.icon-name"] || "") + " " + (p["device.form-factor"] || "")
                      + " " + (p["node.name"] || "")).toLowerCase()
        if (hint.indexOf("headset") >= 0 || hint.indexOf("headphone") >= 0) return "headphones"
        if (hint.indexOf("hands-free") >= 0 || hint.indexOf("hfp") >= 0) return "headphones"
        if (hint.indexOf("bluez") >= 0 || p["device.api"] === "bluez5") return "bluetooth_connected"
        if (hint.indexOf("hdmi") >= 0 || hint.indexOf("tv") >= 0) return "tv"
        return "speaker"
    }

    function isBluetooth(node) {
        if (!node) return false
        const p = node.properties || ({})
        return p["device.api"] === "bluez5"
            || (p["node.name"] || "").toLowerCase().indexOf("bluez") >= 0
    }

    // By name, because properties are empty until the node is bound.
    function isAirPlay(node) {
        return !!node && (node.name || "").indexOf("airplay2_sink.") === 0
    }

    // Make `node` the default output. `preferredDefaultAudioSink` is the
    // sticky form — it survives the device disappearing and reappearing,
    // which is exactly what Bluetooth does on every reconnect.
    function setDefaultSink(node) {
        if (!node) return
        if (root.isAirPlay(node) && root.defaultSink && !root.isAirPlay(root.defaultSink))
            root.localBefore = root.defaultSink.name
        Pipewire.preferredDefaultAudioSink = node
    }
    // Name of the output in use before an AirPlay speaker, to go back to.
    // HomePod saves it.
    property string localBefore: ""
    function setDefaultSource(node) {
        if (node) Pipewire.preferredDefaultAudioSource = node
    }

    function setVolume(node, value) {
        if (!node || !node.audio) return
        const level = Math.max(0, value)
        if (!root.isAirPlay(node)) {
            node.audio.volume = level
            return
        }
        if (root._askedNode !== node) root._sendAsked()
        root._askedNode = node
        root._asked = level
        root._unsent = true
        settle.restart()
        if (!pace.running) {
            root._sendAsked()
            pace.start()
        }
    }
    function volumeOf(node) {
        if (!node || !node.audio) return 0
        return node === root._askedNode ? root._asked : node.audio.volume
    }

    // Every step sent to an AirPlay speaker is a request over the network, and
    // they are handled one at a time. A fast drag would queue dozens, and the
    // sink would report each old level long after the slider had moved on. So
    // only the newest level is sent, a few times a second, and the level asked
    // for is the one shown until the speaker has caught up.
    property var _askedNode: null
    property real _asked: 0
    property bool _unsent: false

    function _sendAsked() {
        if (root._unsent && root._askedNode && root._askedNode.audio)
            root._askedNode.audio.volume = root._asked
        root._unsent = false
    }
    Timer {
        id: pace
        interval: 120
        onTriggered: {
            if (!root._unsent) return
            root._sendAsked()
            pace.restart()
        }
    }
    Timer { id: settle; interval: 700; onTriggered: root._askedNode = null }
    function toggleMute(node) {
        if (node && node.audio) node.audio.muted = !node.audio.muted
    }

    function setDefaultVolume(value) {
        root.setVolume(root.defaultSink, value)
    }

    // Icon for the *current* output, so the bar and shade can show what the
    // volume slider is actually pointed at.
    readonly property string volumeIcon: {
        if (root.muted) return "volume_off"
        const base = root.iconFor(root.defaultSink)
        if (base === "headphones" || base === "bluetooth_connected") return base
        return root.volume > 0.5 ? "volume_up" : "volume_down"
    }
}
