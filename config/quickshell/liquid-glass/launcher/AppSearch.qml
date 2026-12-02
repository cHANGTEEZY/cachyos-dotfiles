import QtQuick

// Ranks things against what was typed. Used for applications and for the
// launcher's system actions, which pass an object with the same fields.
//
// A score is `tier * 1000 + fine`. The tier says *where* the query landed,
// and a higher tier always wins: a name that starts with the query beats any
// keyword match, however often the other app is opened. `fine` (0..800)
// orders matches inside a tier, and the launcher adds its usage boost there.
//
//   12  the name, exactly
//   11  the name starts with it
//   10  a later word of the name starts with it      "web" → Firefox Web Browser
//    9  the words' initials                          "te" → Text Editor
//    8  anywhere in the name
//    7  in the generic name                          "browser"
//    6  a keyword or the command starts with it      "finder" → Dolphin
//    5  inside a keyword or the command
//    4  in the comment
//    3  a category                                   "game"
//    2  a typo of a word in the name                 "fierfox"
//    1  its letters in order, close together         "frfx"
//
// Tiers 1 and 2 are guesses. `fuzzyTier` lets the launcher tell them from a
// real match, so it can still offer to run the query as a command.
QtObject {
    readonly property int fuzzyTier: 2

    function tierOf(score) { return Math.floor(score / 1000) }

    function _score(tier, fine) {
        return tier * 1000 + Math.max(0, Math.min(800, Math.round(fine)))
    }

    // QML hands string lists over as array-likes; undefined when the object
    // has no such field.
    function _list(value) {
        const out = []
        if (!value) return out
        for (let i = 0; i < value.length; i++)
            if (value[i]) out.push(String(value[i]).toLowerCase())
        return out
    }

    // The program a command runs: "/usr/bin/env FOO=1 brave --new" → "brave".
    function _program(entry) {
        const cmd = _list(entry.command)
        const parts = cmd.length > 0 ? cmd : (entry.execString || "").toLowerCase().split(/\s+/)
        for (let i = 0; i < parts.length; i++) {
            const p = parts[i].split("/").pop()
            if (!p || p === "env" || p.indexOf("=") >= 0 || p.startsWith("-")) continue
            return p
        }
        return ""
    }

    // Edit distance where swapping two neighbouring letters counts as one
    // slip, since that is the commonest typo. Gives up past `limit`.
    function _distance(a, b, limit) {
        if (Math.abs(a.length - b.length) > limit) return limit + 1
        let prev2 = null
        let prev = []
        for (let j = 0; j <= b.length; j++) prev.push(j)
        for (let i = 1; i <= a.length; i++) {
            const cur = [i]
            let best = i
            for (let j = 1; j <= b.length; j++) {
                const cost = a[i - 1] === b[j - 1] ? 0 : 1
                let v = Math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost)
                if (prev2 && i > 1 && j > 1 && a[i - 1] === b[j - 2] && a[i - 2] === b[j - 1])
                    v = Math.min(v, prev2[j - 2] + 1)
                cur.push(v)
                if (v < best) best = v
            }
            if (best > limit) return limit + 1
            prev2 = prev
            prev = cur
        }
        return prev[b.length]
    }

    // How far `needle` is from the start of any word: the word is cut to the
    // needle's length, give or take a letter, so "fierf" still finds Firefox.
    function _typo(words, needle) {
        const limit = needle.length >= 7 ? 2 : 1
        let best = limit + 1
        for (let i = 0; i < words.length; i++) {
            const w = words[i]
            if (w.length < 3) continue
            for (let extra = -1; extra <= 1; extra++) {
                const len = needle.length + extra
                if (len < 3 || (extra > 0 && len > w.length)) continue
                const d = _distance(needle, w.slice(0, len), limit)
                if (d < best) best = d
            }
        }
        return best <= limit ? best : -1
    }

    // Letters of `needle` in order inside `name`. Returns the length of the
    // stretch they cover, or -1. A stretch much longer than the needle is a
    // coincidence, not a match.
    function _subsequence(name, needle) {
        let best = -1
        for (let start = name.indexOf(needle[0]); start >= 0; start = name.indexOf(needle[0], start + 1)) {
            let at = start
            let ok = true
            for (let i = 1; i < needle.length; i++) {
                at = name.indexOf(needle[i], at + 1)
                if (at < 0) { ok = false; break }
            }
            if (!ok) break
            const span = at - start + 1
            if (best < 0 || span < best) best = span
        }
        return best >= 0 && best <= needle.length * 2 + 1 ? best : -1
    }

    // `needle` must already be trimmed and lower-case. -1 means no match.
    function score(entry, needle) {
        const name = (entry.name || "").toLowerCase()
        if (name === needle) return _score(12, 800)
        if (name.startsWith(needle)) return _score(11, 800 - name.length)

        const words = name.split(/[\s\-_.:()]+/).filter(w => w !== "")
        for (let i = 1; i < words.length; i++)
            if (words[i].startsWith(needle)) return _score(10, 800 - i * 20 - name.length)

        if (needle.length >= 2 && words.length >= 2) {
            const initials = words.map(w => w[0]).join("")
            if (initials.startsWith(needle)) return _score(9, 800 - name.length)
        }

        if (name.includes(needle)) return _score(8, 800 - name.indexOf(needle) * 4 - name.length)

        const generic = (entry.genericName || "").toLowerCase()
        if (generic.includes(needle)) return _score(7, 800 - generic.length)

        const keywords = _list(entry.keywords)
        const program = _program(entry)
        if (program.startsWith(needle)) return _score(6, 800 - program.length)
        if (keywords.some(k => k.startsWith(needle))) return _score(6, 400)
        // One letter inside a keyword says nothing.
        if (needle.length >= 2) {
            if (program.includes(needle)) return _score(5, 800 - program.length)
            if (keywords.some(k => k.includes(needle))) return _score(5, 400)
        }

        const comment = (entry.comment || "").toLowerCase()
        if (needle.length >= 2 && comment.includes(needle)) return _score(4, 400)

        if (needle.length >= 3 && _list(entry.categories).some(c => c.startsWith(needle)))
            return _score(3, 400)

        // Guesses, only once there is enough typed to guess from.
        if (needle.length >= 4 && needle.indexOf(" ") < 0) {
            const slips = _typo(words, needle)
            if (slips >= 0) return _score(2, 800 - slips * 200 - name.length)
        }
        if (needle.length >= 3 && needle.indexOf(" ") < 0) {
            const span = _subsequence(name, needle)
            if (span >= 0) return _score(1, 800 - (span - needle.length) * 60 - name.length)
        }
        return -1
    }
}
