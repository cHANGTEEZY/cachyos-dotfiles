import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    id: root

    property string monitorName: ""
    property bool reduced: false
    property var previews: ({})
    ListModel { id: cards }

    // Keep delegates and capture handles when the order or stack depth changes.
    function reconcile(data) {
        root.monitorName = data.monitor
        root.reduced = data.reduced
        const next = data.cards
        for (let i = cards.count - 1; i >= 0; --i) {
            if (!next.some(c => c.address === cards.get(i).address)) cards.remove(i)
        }
        for (let i = 0; i < next.length; ++i) {
            const c = next[i]
            const row = { address: c.address, app: c.app, depth: c.count,
                          previewKey: c.address + ":" + c.stableId }
            let j = i
            while (j < cards.count && cards.get(j).address !== c.address) ++j
            if (j === cards.count) cards.insert(i, row)
            else {
                if (j !== i) cards.move(j, i, 1)
                cards.set(i, row)
            }
        }
    }

    FileView {
        id: modelFile
        path: Quickshell.env("STAGE_MODEL")
        watchChanges: true
        preload: true
        onFileChanged: reload()
        onLoaded: root.reconcile(JSON.parse(modelFile.text()))
    }

    FileView {
        id: previewFile
        path: Quickshell.env("STAGE_PREVIEWS")
        watchChanges: true
        preload: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try { root.previews = JSON.parse(previewFile.text()) }
            catch (e) { root.previews = ({}) }
        }
        onLoadFailed: root.previews = ({})
    }

    // Quickshell can kill its worker on reload without a graceful exit.
    // A stale panel must never keep a reserved strip after that.
    FileView {
        id: parentCheck
        path: "/proc/" + Quickshell.env("STAGE_PARENT") + "/comm"
        printErrors: false
        onLoadFailed: Qt.quit()
    }
    Timer {
        interval: 2000
        running: true
        repeat: true
        onTriggered: parentCheck.reload()
    }

    Variants {
        model: Quickshell.screens
        delegate: StageRail {
            required property ShellScreen modelData
            screen: modelData
            items: cards
            previews: root.previews
            reduced: root.reduced
            onMonitor: modelData.name === root.monitorName
        }
    }
}
