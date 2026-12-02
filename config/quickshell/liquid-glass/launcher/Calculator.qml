import QtQuick
import Quickshell.Io

// Works out the launcher's query as arithmetic or a unit conversion, with
// qalc. Bind `input` to the query; `answer` is the result for exactly that
// input, or "" while there is none.
Item {
    id: root
    visible: false

    property string input: ""

    // The input, if it reads as something to calculate: it needs a digit and
    // an operator (or " to " for conversions). That keeps app names such as
    // "7zip" or "mp3" out, and qalc from being run on every keystroke.
    readonly property string expression: {
        const q = root.input.trim()
        if (q === "" || q.length > 200 || q.startsWith(">")) return ""
        if (!/\d/.test(q)) return ""
        if (!/[+\-*\/^%()=]| to /i.test(q)) return ""
        return q
    }

    // What `answer` belongs to. The answer only counts while this still
    // equals `expression`, so a late result never shows for newer input.
    property string solved: ""
    property string result: ""
    readonly property string answer:
        root.expression !== "" && root.solved === root.expression ? root.result : ""

    onExpressionChanged: {
        if (root.expression === "") debounce.stop()
        else debounce.restart()
    }

    Timer {
        id: debounce
        interval: 120
        onTriggered: root._run()
    }

    function _run() {
        if (root.expression === "") return
        // One at a time. If qalc is still busy, try again when it is done.
        if (proc.running) {
            proc.again = true
            return
        }
        proc.asked = root.expression
        proc.failed = false
        proc.running = true
    }

    Process {
        id: proc
        property string asked: ""
        property bool again: false
        property bool failed: false

        // `--` so an expression that starts with a minus is not read as an
        // option. The timeout covers input that would grind for a long time.
        //
        // qalc answers a conversion in mixed units ("5 km to miles" gives
        // "3 mi + 188 yd + 2.39 in"). When it does, ask again with the unit
        // prefixed by "-", which is its way of saying "this unit only".
        command: ["sh", "-c",
            'out=$(timeout 2 qalc -t -- "$1") || exit 1\n'
            + 'case "$out" in *" + "*) case "$1" in *" to "*)\n'
            + '  plain=$(timeout 2 qalc -t -- "${1% to *} to -${1##* to }") \\\n'
            + '    && [ -n "$plain" ] && out=$plain ;;\n'
            + 'esac ;; esac\n'
            + 'printf "%s\\n" "$out"\n',
            "sh", proc.asked]
        stdout: StdioCollector {
            onStreamFinished: {
                // qalc can print warnings first; the answer is the last line.
                const lines = text.split("\n").map(l => l.trim()).filter(l => l !== "")
                const last = lines.length > 0 ? lines[lines.length - 1] : ""
                root.solved = proc.asked
                root.result = proc.failed || /^(error|warning)\b/i.test(last) ? "" : last
            }
        }
        // qalc exits non-zero when it could not make sense of the input, and
        // still prints a (meaningless) result.
        onExited: (code) => {
            if (code !== 0) {
                proc.failed = true
                if (root.solved === proc.asked) root.result = ""
            }
            if (proc.again) {
                proc.again = false
                Qt.callLater(root._run)
            }
        }
    }
}
