pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The apps kept on the dock, in dock order, shared by the dock on every
// screen and by Spotlight. Saved as desktop-entry ids in dock.json; until
// that file exists the dock shows the defaults below.
Singleton {
    id: root

    readonly property var defaults: [
        "brave-browser", "zen", "kitty", "Alacritty",
        "org.kde.dolphin", "spotify-launcher", "cursor", "firefox"
    ]

    readonly property var ids: store.ids || []

    FileView {
        id: file
        path: Quickshell.shellPath("dock.json")
        // Missing until the first change; the defaults apply.
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        adapter: JsonAdapter {
            id: store
            property var ids: root.defaults
        }
    }

    // The desktop entry a saved id stands for. The defaults are short names
    // ("zen"), so they are looked up loosely; ids pinned later are exact.
    function entryFor(id) {
        if (!id) return null
        return DesktopEntries.byId(id)
            || DesktopEntries.byId(id + ".desktop")
            || DesktopEntries.heuristicLookup(id)
    }

    // Where the app with this desktop-entry id is in the list, or -1.
    function indexOf(entryId) {
        if (!entryId) return -1
        const list = root.ids
        for (let i = 0; i < list.length; i++) {
            if (list[i] === entryId) return i
            const entry = root.entryFor(list[i])
            if (entry && entry.id === entryId) return i
        }
        return -1
    }

    function contains(entryId) { return root.indexOf(entryId) >= 0 }

    // Only apps with a desktop entry can be kept: the dock needs one to
    // start the app again once it is closed.
    function pin(entryId, at) {
        if (root.contains(entryId) || !DesktopEntries.byId(entryId)) return
        const next = root.ids.slice()
        const i = at === undefined || at < 0 || at > next.length ? next.length : at
        next.splice(i, 0, entryId)
        root._save(next)
    }

    function unpin(entryId) {
        const i = root.indexOf(entryId)
        if (i < 0) return
        const next = root.ids.slice()
        next.splice(i, 1)
        root._save(next)
    }

    function toggle(entryId) {
        if (root.contains(entryId)) root.unpin(entryId)
        else root.pin(entryId)
    }

    function move(from, to) {
        const next = root.ids.slice()
        if (from < 0 || from >= next.length || from === to) return
        const item = next.splice(from, 1)[0]
        next.splice(Math.max(0, Math.min(to, next.length)), 0, item)
        root._save(next)
    }

    // Reassign rather than mutate in place: JsonAdapter only notices a new
    // list, not a changed element inside the existing one.
    function _save(list) {
        store.ids = list
        file.writeAdapter()
    }
}
