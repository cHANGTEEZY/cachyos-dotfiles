import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import Qt.labs.folderlistmodel
import "../../components"
import "../../services"
import "../../themes"
import "../components"

// Appearance: color scheme, accent, wallpaper, shape/motion and typography.
//
// Most of this pane used to be decorative — the accent swatches all painted
// `Material3.primary` so every one looked identical, the font controls moved
// an index nothing read, and "Dynamic color" was a bare bool. Everything here
// now writes through Material3's setters, which persist to theme.json and
// take effect across the whole shell immediately.
Flickable {
    id: root
    contentWidth: width
    contentHeight: col.implicitHeight + 48
    clip: true

    // ── System theme lists, read live ────────────────────────────
    property var gtkThemes: ["Adwaita-dark"]
    property var iconThemes: ["Papirus-Dark"]
    property var cursorThemes: ["Adwaita"]

    // Only faces that are actually installed are offered — the old hardcoded
    // ["Roboto", "Inter", "IBM Plex Sans"] listed fonts this machine does not
    // have, so picking one would have silently fallen back to a default.
    property var fontFamilies: ["JetBrainsMono Nerd Font"]

    function readGsettings() {
        gtkReadProc.running = true
        iconReadProc.running = true
        cursorReadProc.running = true
    }
    function applyGsetting(key, value) {
        applyProc.command = ["gsettings", "set", "org.gnome.desktop.interface", key, value]
        applyProc.running = true
    }
    function indexFor(list, name) {
        const i = list.indexOf(name)
        return i >= 0 ? i : 0
    }
    function unquote(s) {
        return s.trim().replace(/^'|'$/g, "")
    }

    property string gtkCurrent: ""
    property string iconCurrent: ""
    property string cursorCurrent: ""

    Process {
        id: gtkReadProc
        command: ["gsettings", "get", "org.gnome.desktop.interface", "gtk-theme"]
        stdout: StdioCollector { onStreamFinished: root.gtkCurrent = root.unquote(text) }
    }
    Process {
        id: iconReadProc
        command: ["gsettings", "get", "org.gnome.desktop.interface", "icon-theme"]
        stdout: StdioCollector { onStreamFinished: root.iconCurrent = root.unquote(text) }
    }
    Process {
        id: cursorReadProc
        command: ["gsettings", "get", "org.gnome.desktop.interface", "cursor-theme"]
        stdout: StdioCollector { onStreamFinished: root.cursorCurrent = root.unquote(text) }
    }
    Process { id: applyProc }
    Process { id: wallpaperProc }
    Process { id: openDirProc }

    // Enumerate what's installed rather than hardcoding names.
    Process {
        id: gtkListProc
        command: ["bash", "-c",
            "ls -1 /usr/share/themes ~/.themes 2>/dev/null | sort -u | grep -v '^$'"]
        stdout: StdioCollector {
            onStreamFinished: {
                const list = text.trim().split("\n").filter(t => t !== "")
                if (list.length > 0) root.gtkThemes = list
            }
        }
    }
    Process {
        id: iconListProc
        command: ["bash", "-c",
            "ls -1 /usr/share/icons ~/.local/share/icons 2>/dev/null | sort -u | grep -v '^$'"]
        stdout: StdioCollector {
            onStreamFinished: {
                const list = text.trim().split("\n").filter(t => t !== "")
                if (list.length > 0) {
                    root.iconThemes = list
                    // Cursor themes live in the same directories; the ones
                    // that ship a `cursors/` subdir are the cursor themes.
                    root.cursorThemes = list
                }
            }
        }
    }
    Process {
        id: fontListProc
        // Mono and Nerd faces only: this is a terminal-styled shell, and the
        // full fc-list is hundreds of entries deep.
        command: ["bash", "-c",
            "fc-list : family | tr ',' '\\n' | sort -u | "
            + "grep -iE 'mono|nerd font$|iosevka' | grep -viE 'emoji|symbols|awesome' | head -40"]
        stdout: StdioCollector {
            onStreamFinished: {
                const list = text.trim().split("\n").filter(t => t !== "")
                // A preset's own face may not be a mono one; keep it
                // selectable so the picker shows what is actually in use.
                if (list.indexOf(Material3.fontFamily) < 0) list.unshift(Material3.fontFamily)
                if (list.length > 0) root.fontFamilies = list
            }
        }
    }

    // ── Wallpapers, read from disk ───────────────────────────────
    readonly property string wallpaperDir: Paths.wallpapers
    property var wallpapers: []
    property string currentWallpaper: ""

    Process {
        id: wallpaperListProc
        command: ["bash", "-c",
            "ls -1 " + root.wallpaperDir
            + " 2>/dev/null | grep -iE '\\.(jpg|jpeg|png|webp)$'"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.wallpapers = text.trim().split("\n").filter(t => t !== "")
            }
        }
    }

    // Which wallpaper is actually up right now. Without this the property
    // stayed empty until you picked one in this session, which left the
    // dynamic-color quantizer with no source — so the toggle did nothing at
    // all on a freshly opened window.
    Process {
        id: currentWallpaperProc
        command: ["bash", "-c",
            "awww query 2>/dev/null | head -1 | sed -n 's/.*image: //p'"]
        stdout: StdioCollector {
            onStreamFinished: {
                const path = text.trim()
                if (path !== "") root.currentWallpaper = path.split("/").pop()
            }
        }
    }

    function applyWallpaper(fileName) {
        root.currentWallpaper = fileName
        wallpaperProc.command = ["awww", "img", root.wallpaperDir + fileName, "-a"]
        wallpaperProc.running = true
    }

    Component.onCompleted: {
        readGsettings()
        gtkListProc.running = true
        iconListProc.running = true
        fontListProc.running = true
        wallpaperListProc.running = true
        currentWallpaperProc.running = true
    }

    // ── Dynamic color ────────────────────────────────────────────
    // Pulls a palette out of the current wallpaper and hands the most
    // chromatic entry to the theme as its accent. Runs only while the
    // feature is on, since quantizing an image is not free.
    ColorQuantizer {
        id: quantizer
        source: Material3.dynamicColor && root.currentWallpaper !== ""
            ? Qt.resolvedUrl("file://" + root.wallpaperDir + root.currentWallpaper)
            : ""
        depth: 3            // 2^3 = 8 representative colors
        rescaleSize: 64     // downsample first; full-res adds cost, not accuracy

        onColorsChanged: {
            if (!Material3.dynamicColor || colors.length === 0) return
            // Prefer saturated, mid-brightness colors: the literal dominant
            // color of a photo is usually a desaturated sky or shadow, which
            // makes a terrible accent against a dark UI.
            let best = colors[0]
            let bestScore = -1
            for (let i = 0; i < colors.length; i++) {
                const c = colors[i]
                const max = Math.max(c.r, c.g, c.b)
                const min = Math.min(c.r, c.g, c.b)
                const sat = max > 0 ? (max - min) / max : 0
                const lightnessPenalty = Math.abs(0.6 - max)
                const score = sat - lightnessPenalty
                if (score > bestScore) { bestScore = score; best = c }
            }

            // Take the hue, not the literal pixel. A dark or hazy wallpaper
            // yields something like #87504e — a muddy brick that disappears
            // against these near-black grounds. The six hand-picked accents
            // all sit around S 0.4-0.7 / V 0.85, so the sample is pushed into
            // that same band, which is what keeps a wallpaper-derived accent
            // as legible as a chosen one.
            const hue = best.hsvHue
            if (hue < 0) return   // achromatic sample: no hue to work with
            Material3.setDynamicAccent(Qt.hsva(
                hue,
                Math.max(0.42, Math.min(0.70, best.hsvSaturation)),
                0.85,
                1))
        }
    }

    Column {
        id: col
        x: 24; y: 24
        width: root.width - 48
        spacing: 20

        SectionHeader {
            width: parent.width
            eyebrow: "Personalization"
            title: "Appearance & Themes"
            description: "Pick a theme, then tune its color, shape, motion and typography."
        }

        SettingsSection {
            title: "Theme"

            // One card per file in themes/presets. Dropping a new .json in
            // that folder is all it takes to add a theme here.
            Flow {
                width: parent.width
                spacing: 10

                Repeater {
                    model: FolderListModel {
                        folder: "file://" + Quickshell.shellPath("themes/presets")
                        nameFilters: ["*.json"]
                        showDirs: false
                        sortField: FolderListModel.Name
                    }

                    delegate: Item {
                        id: card
                        required property string fileBaseName
                        required property string filePath
                        readonly property bool selected: fileBaseName === Material3.presetId
                        property var info: null
                        // Swatches show the dark scheme: it is what each
                        // preset is designed around, and it stays the same
                        // whichever mode is active right now.
                        readonly property var scheme: info ? info.dark : null

                        visible: info !== null
                        width: 196
                        height: 104

                        FileView {
                            path: card.filePath
                            watchChanges: true
                            onFileChanged: reload()
                            onLoaded: {
                                try { card.info = JSON.parse(text()) }
                                catch (e) { card.info = null }
                            }
                        }

                        Surface {
                            anchors.fill: parent
                            radius: Material3.shapeSM
                            restColor: card.scheme ? card.scheme.surface : Material3.surfaceContainerHighest
                            borderColorRest: card.selected ? Material3.primary : Material3.outlineVariant

                            StateLayer {
                                anchors.fill: parent
                                radius: Material3.shapeSM
                                color: Material3.on.surface
                                onTapped: Material3.setPreset(card.fileBaseName)
                            }

                            Column {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 6

                                Row {
                                    spacing: 4
                                    Repeater {
                                        model: card.scheme ? [card.scheme.surfaceContainerHighest,
                                            card.scheme.primary, card.scheme.secondary,
                                            card.scheme.tertiary, card.scheme.on.surface] : []
                                        delegate: Rectangle {
                                            required property string modelData
                                            width: 22; height: 22
                                            radius: card.info.shape ? Math.min(11, card.info.shape[1]) : 2
                                            color: modelData
                                        }
                                    }
                                }
                                Text {
                                    width: parent.width
                                    text: card.info ? card.info.name : ""
                                    color: card.scheme ? card.scheme.on.surface : Material3.on.surface
                                    font.family: card.info && card.info.font ? card.info.font : Material3.fontFamily
                                    font.pixelSize: Material3.bodySize
                                    font.weight: Font.Medium
                                    elide: Text.ElideRight
                                }
                                Text {
                                    width: parent.width
                                    text: card.info ? card.info.description : ""
                                    color: card.scheme ? card.scheme.on.surfaceVariant : Material3.on.surfaceVariant
                                    font.family: Material3.fontFamily
                                    font.pixelSize: Material3.labelSize
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }
            }
        }

        SettingsSection {
            title: "Color scheme"

            SettingsRow {
                label: "Theme"
                description: "Light, dark, or following the time of day."
                SegmentedButton {
                    options: ["Light", "Dark", "Auto"]
                    currentIndex: Material3.themeMode === "light" ? 0
                        : Material3.themeMode === "dark" ? 1 : 2
                    onSelected: (i) => Material3.setThemeMode(
                        i === 0 ? "light" : i === 1 ? "dark" : "auto")
                }
            }

            SettingsRow {
                label: "Dynamic color"
                description: Material3.dynamicColor
                    ? "Accent is sampled from the current wallpaper."
                    : "Derive the accent from the current wallpaper."
                MSwitch {
                    checked: Material3.dynamicColor
                    onToggled: (c) => Material3.setDynamicColor(c)
                }
            }
        }

        SettingsSection {
            title: "Accent palette"

            Flow {
                width: parent.width
                spacing: 10
                // Manual swatches are meaningless while the wallpaper drives
                // the accent, so the whole group dims and stops responding.
                enabled: !Material3.dynamicColor
                opacity: enabled ? 1 : Material3.stateDisable

                Behavior on opacity { NumberAnimation { duration: Material3.durationShort } }

                Repeater {
                    model: Material3.accents

                    delegate: Item {
                        id: swatch
                        required property var modelData
                        readonly property bool selected: modelData.key === Material3.accentKey

                        width: 84
                        height: 64

                        Surface {
                            anchors.fill: parent
                            radius: Material3.shapeSM
                            restColor: Material3.surfaceContainerHighest
                            borderColorRest: swatch.selected
                                ? swatch.modelData.color : Material3.outlineVariant

                            StateLayer {
                                anchors.fill: parent
                                radius: Material3.shapeSM
                                color: swatch.modelData.color
                                onTapped: Material3.setAccent(swatch.modelData.key)
                            }

                            Column {
                                anchors.centerIn: parent
                                spacing: 6

                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 22
                                    height: 22
                                    radius: Material3.shapeXS
                                    // The swatch paints its *own* hue — the
                                    // whole point of the control, and exactly
                                    // what the old version failed to do.
                                    color: swatch.modelData.color
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: swatch.modelData.name
                                    color: swatch.selected
                                        ? swatch.modelData.color : Material3.on.surfaceVariant
                                    font.family: Material3.fontFamilyMono
                                    font.pixelSize: Material3.labelSize
                                }
                            }
                        }
                    }
                }
            }
        }

        SettingsSection {
            title: "Wallpaper"

            Flow {
                width: parent.width
                spacing: 10

                Repeater {
                    model: root.wallpapers

                    delegate: Item {
                        id: tile
                        required property string modelData
                        readonly property bool selected: modelData === root.currentWallpaper

                        width: 120
                        height: 76

                        ClippingRectangle {
                            anchors.fill: parent
                            radius: Material3.shapeSM
                            color: Material3.surfaceContainerHighest

                            Image {
                                anchors.fill: parent
                                source: "file://" + root.wallpaperDir + tile.modelData
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                sourceSize.width: 240
                            }
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: Material3.shapeSM
                            color: "transparent"
                            border.width: tile.selected ? 2 : 0
                            border.color: Material3.primary
                        }

                        StateLayer {
                            anchors.fill: parent
                            radius: Material3.shapeSM
                            color: Material3.on.surface
                            onTapped: root.applyWallpaper(tile.modelData)
                        }

                        Text {
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.margins: 6
                            text: tile.modelData.replace(/\.(jpg|jpeg|png|webp)$/i, "")
                            color: "white"
                            font.family: Material3.fontFamilyMono
                            font.pixelSize: Material3.labelSize
                            elide: Text.ElideRight
                            style: Text.Outline
                            styleColor: "#c0000000"
                        }
                    }
                }

                // No file-chooser dialog is installed on this machine, so
                // "Add" opens the wallpaper directory in the file manager and
                // rescans afterwards — the grid is read from disk, so a file
                // dropped in there simply appears.
                Item {
                    width: 120
                    height: 76

                    Surface {
                        anchors.fill: parent
                        radius: Material3.shapeSM
                        restColor: Material3.surfaceContainerHighest
                        borderColorRest: Material3.outlineVariant

                        StateLayer {
                            anchors.fill: parent
                            radius: Material3.shapeSM
                            color: Material3.on.surfaceVariant
                            onTapped: {
                                Quickshell.execDetached(["xdg-open", root.wallpaperDir])
                                rescanTimer.restart()
                            }
                        }

                        Column {
                            anchors.centerIn: parent
                            spacing: 4
                            Icon {
                                anchors.horizontalCenter: parent.horizontalCenter
                                name: "add"
                                size: 20
                                color: Material3.on.surfaceVariant
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: "Add"
                                color: Material3.on.surfaceVariant
                                font.family: Material3.fontFamilyMono
                                font.pixelSize: Material3.labelSize
                            }
                        }
                    }
                }
            }

            // Re-read the directory a few seconds after the file manager
            // opens, so a newly-copied wallpaper shows up without a restart.
            Timer {
                id: rescanTimer
                interval: 4000
                repeat: true
                triggeredOnStart: false
                property int ticks: 0
                onTriggered: {
                    wallpaperListProc.running = true
                    ticks++
                    if (ticks >= 5) { ticks = 0; stop() }
                }
            }
        }

        SettingsSection {
            title: "Shape & motion"

            LabeledSlider {
                id: roundness
                width: parent.width
                label: "Corner roundness"
                valueText: Math.round(Material3.shapeScale * 100) + "%"
                value: Material3.shapeScale
                maxValue: 3.0
                onMoved: (v) => Material3.shapeScale = v
                onCommitted: (v) => Material3.setShapeScale(v)
            }

            SettingsRow {
                label: "Reduce motion"
                description: "Removes transitions across the shell."
                MSwitch {
                    checked: Material3.reduceMotion
                    onToggled: (c) => Material3.setReduceMotion(c)
                }
            }
        }

        SettingsSection {
            title: "Application theming"

            SettingsRow {
                label: "GTK theme"
                MSelect {
                    options: root.gtkThemes
                    currentIndex: root.indexFor(root.gtkThemes, root.gtkCurrent)
                    onSelected: (i) => {
                        root.gtkCurrent = root.gtkThemes[i]
                        root.applyGsetting("gtk-theme", root.gtkThemes[i])
                    }
                }
            }
            SettingsRow {
                label: "Icon theme"
                MSelect {
                    options: root.iconThemes
                    currentIndex: root.indexFor(root.iconThemes, root.iconCurrent)
                    onSelected: (i) => {
                        root.iconCurrent = root.iconThemes[i]
                        root.applyGsetting("icon-theme", root.iconThemes[i])
                    }
                }
            }
            SettingsRow {
                label: "Cursor"
                MSelect {
                    options: root.cursorThemes
                    currentIndex: root.indexFor(root.cursorThemes, root.cursorCurrent)
                    onSelected: (i) => {
                        root.cursorCurrent = root.cursorThemes[i]
                        root.applyGsetting("cursor-theme", root.cursorThemes[i])
                    }
                }
            }
        }

        SettingsSection {
            title: "Typography"

            SettingsRow {
                label: "Interface font"
                description: "Applies to the bar, shade and this window."
                MSelect {
                    options: root.fontFamilies
                    currentIndex: root.indexFor(root.fontFamilies, Material3.fontFamily)
                    onSelected: (i) => Material3.setFont(root.fontFamilies[i])
                }
            }

            LabeledSlider {
                id: fontSize
                width: parent.width
                label: "Font size"
                // Scale, not points: the type scale has five steps and they
                // need to keep their relative proportions.
                valueText: Math.round(Material3.fontScale * 100) + "%"
                value: Material3.fontScale
                maxValue: 1.6
                onMoved: (v) => Material3.fontScale = Math.max(0.7, v)
                onCommitted: (v) => Material3.setFontScale(Math.max(0.7, v))
            }
        }
    }
}
