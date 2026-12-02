pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Clipboard history, read from cliphist. The two `wl-paste --watch cliphist
// store` watchers started in hypr/hyprland.lua record everything that is
// copied; this only lists, re-copies and deletes what they stored.
Singleton {
    id: root

    // Newest first: { id, text, kind, detail, thumbKey }
    //   kind: "text" | "link" | "file" | "color" | "image"
    property var entries: []
    // False until the first listing has come back.
    property bool loaded: false
    // thumbKey -> path of the decoded preview, once it is on disk.
    property var thumbs: ({})

    // Previews live in the runtime dir: memory-backed, private to the user,
    // gone at logout.
    readonly property string thumbDir:
        (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/quickshell-clipboard"
    // Only the newest images get a preview; older ones show an icon.
    readonly property int maxThumbs: 60

    function refresh() {
        if (!lister.running) lister.running = true
    }

    // Puts an entry back on the clipboard. The watcher then stores it again,
    // which moves it to the top of the history.
    function copy(entry) {
        if (!entry) return
        const type = entry.kind === "image" ? "image/" + entry.mime : ""
        // Decoded to a file first, not piped straight into wl-copy: if the
        // entry is gone, a pipe would hand wl-copy nothing and replace the
        // clipboard with an empty one.
        Quickshell.execDetached(["sh", "-c",
            'umask 077; mkdir -p "$3" || exit 1\n'
            + 'tmp=$(mktemp "$3/copy.XXXXXX") || exit 1\n'
            + 'if cliphist decode "$1" > "$tmp" 2>/dev/null && [ -s "$tmp" ]; then\n'
            + '  if [ -n "$2" ]; then wl-copy -t "$2" < "$tmp"; else wl-copy < "$tmp"; fi\n'
            + 'fi\n'
            + 'rm -f "$tmp"\n',
            "sh", entry.id, type, root.thumbDir])
    }

    // Removes an entry from the history. If it is also what the clipboard
    // holds right now, the clipboard is emptied too: a deleted entry that
    // can still be pasted is not deleted.
    function remove(entry) {
        if (!entry) return
        root.entries = root.entries.filter(e => e.id !== entry.id)
        const thumb = entry.thumbKey ? root.thumbDir + "/" + entry.thumbKey : ""
        Quickshell.execDetached(["sh", "-c",
            'want=$(cliphist decode "$1" 2>/dev/null | sha1sum)\n'
            + 'empty=$(: | sha1sum)\n'
            + 'if [ "$want" != "$empty" ]; then\n'
            + '  if [ "$(wl-paste -n -t text 2>/dev/null | sha1sum)" = "$want" ] \\\n'
            + '    || [ "$(wl-paste -t image 2>/dev/null | sha1sum)" = "$want" ]; then\n'
            + '    wl-copy --clear\n'
            + '  fi\n'
            + 'fi\n'
            + 'printf \'%s\\t\\n\' "$1" | cliphist delete\n'
            + '[ -n "$2" ] && rm -f "$2"\n',
            "sh", entry.id, thumb])
    }

    // Forgets everything, including what is on the clipboard now.
    function wipe() {
        root.entries = []
        root.thumbs = ({})
        Quickshell.execDetached(["sh", "-c",
            'cliphist wipe; wl-copy --clear; rm -rf "$1"', "sh", root.thumbDir])
    }

    function _parse(text) {
        const out = []
        const wanted = []
        const lines = text.split("\n")
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i]
            const tab = line.indexOf("\t")
            if (tab <= 0) continue
            const id = line.slice(0, tab)
            const body = line.slice(tab + 1)

            // cliphist prints images as "[[ binary data 330 KiB png 1024x682 ]]".
            const bin = body.match(/^\[\[ binary data (.+) (\w+) (\d+)x(\d+) \]\]$/)
            if (bin) {
                const mime = bin[2].toLowerCase() === "jpg" ? "jpeg" : bin[2].toLowerCase()
                // Size is part of the name because cliphist starts its ids
                // over after a wipe, so an id alone can come to mean another
                // image.
                const key = wanted.length < root.maxThumbs
                    ? id + "-" + bin[3] + "x" + bin[4] + ".png" : ""
                if (key) wanted.push(id + ":" + key)
                out.push({
                    id: id, kind: "image", text: "Image", mime: mime,
                    detail: bin[3] + " × " + bin[4] + "  ·  " + bin[1] + "  ·  " + bin[2].toUpperCase(),
                    thumbKey: key
                })
                continue
            }

            const trimmed = body.trim()
            let kind = "text"
            if (/^(https?|ftp):\/\/\S+$/i.test(trimmed)) kind = "link"
            else if (/^(file:\/\/|~?\/)\S*$/.test(trimmed) && trimmed.length > 1) kind = "file"
            else if (/^#([0-9a-f]{3}|[0-9a-f]{6}|[0-9a-f]{8})$/i.test(trimmed)) kind = "color"
            out.push({ id: id, kind: kind, text: body, mime: "", detail: "", thumbKey: "" })
        }
        root.entries = out
        root.loaded = true

        // A run that is still going keeps the list it started with; the new
        // one is picked up when it exits.
        if (thumber.running) {
            thumber.queued = wanted
        } else {
            thumber.wanted = wanted
            thumber.running = true
        }
    }

    Process {
        id: lister
        // A wider preview than the default 100 characters: rows show two
        // lines, and the search matches against this text.
        command: ["cliphist", "-preview-width", "220", "list"]
        stdout: StdioCollector {
            onStreamFinished: root._parse(text)
        }
    }

    // Decodes the images that have no preview yet (scaled down, so a stack of
    // 4K screenshots does not sit in memory at full size) and drops previews
    // whose entry is gone. Prints the keys that are on disk afterwards.
    Process {
        id: thumber
        property var wanted: []
        property var queued: null
        onExited: {
            if (!queued) return
            wanted = queued
            queued = null
            running = true
        }
        command: ["sh", "-c",
            'dir="$1"; shift\n'
            + 'umask 077; mkdir -p "$dir" || exit 1\n'
            + 'keep=" "\n'
            + 'for spec in "$@"; do\n'
            + '  id=${spec%%:*}; f=${spec#*:}\n'
            + '  if [ ! -s "$dir/$f" ]; then\n'
            + '    if command -v magick >/dev/null 2>&1; then\n'
            + '      cliphist decode "$id" | magick - -thumbnail "360x240>" "png:$dir/$f" 2>/dev/null\n'
            + '    else\n'
            + '      cliphist decode "$id" > "$dir/$f" 2>/dev/null\n'
            + '    fi\n'
            + '  fi\n'
            + '  keep="$keep$f "\n'
            + '  [ -s "$dir/$f" ] && printf "%s\\n" "$f"\n'
            + 'done\n'
            + 'for p in "$dir"/*; do\n'
            + '  [ -e "$p" ] || continue\n'
            // copy() keeps a short-lived temp file in here too.
            + '  case "${p##*/}" in copy.*) continue ;; esac\n'
            + '  case "$keep" in *" ${p##*/} "*) ;; *) rm -f "$p" ;; esac\n'
            + 'done\n',
            "sh", root.thumbDir].concat(thumber.wanted)
        stdout: StdioCollector {
            onStreamFinished: {
                const next = {}
                const keys = text.split("\n")
                for (let i = 0; i < keys.length; i++)
                    if (keys[i]) next[keys[i]] = root.thumbDir + "/" + keys[i]
                root.thumbs = next
            }
        }
    }
}
