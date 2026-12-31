import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import "components"
import "themes"

// Theme picker, opened with Super+Shift+T. Same full-screen strip as the
// wallpaper picker: the theme in the middle is large, the ones beside it
// shrink, and Enter or a click applies it. Light, Dark and Auto sit above
// the strip and apply at once. The swatches under the strip set the accent.
PanelWindow {
    id: root

    property bool opened: false
    property int selectedIndex: 0
    // { id, info } per file in themes/presets, sorted by name.
    property var themes: []
    // Accent chosen on a theme that is still loading. Applying a theme resets
    // the accent to that theme's default, so this is applied once it has loaded.
    property string pendingTheme: ""
    property string pendingAccent: ""

    readonly property var modes: [
        { id: "light", label: "Light", icon: "light_mode" },
        { id: "dark", label: "Dark", icon: "dark_mode" },
        { id: "auto", label: "Auto", icon: "schedule" }
    ]

    readonly property var selected: root.themes.length > root.selectedIndex
        ? root.themes[root.selectedIndex] : null
    readonly property string currentName: (Material3.preset && Material3.preset.name)
        ? Material3.preset.name : Material3.presetId
    readonly property string modeLabel: Material3.themeMode === "auto"
        ? (Material3.darkMode ? "Auto · Dark" : "Auto · Light")
        : (Material3.themeMode === "light" ? "Light" : "Dark")

    function focusedScreen() {
        const mon = Hyprland.focusedMonitor
        if (!mon) return null
        const screens = Quickshell.screens
        for (let i = 0; i < screens.length; i++)
            if (screens[i].name === mon.name) return screens[i]
        return null
    }

    function open() {
        const target = root.focusedScreen()
        if (target) root.screen = target
        root.opened = true
        root.selectCurrent()
        strip.forceActiveFocus()
        Qt.callLater(root.centerSelected)
    }
    function close() { root.opened = false }
    function toggle() { if (root.opened) root.close(); else root.open() }

    function selectCurrent() {
        const i = root.themes.findIndex(t => t.id === Material3.presetId)
        root.selectedIndex = i < 0 ? 0 : i
    }
    function move(delta) {
        if (!root.themes.length) return
        root.selectedIndex = Math.max(0, Math.min(root.themes.length - 1, root.selectedIndex + delta))
        root.centerSelected(true)
    }
    function centerSelected(animate = false) {
        if (!root.opened || !root.selected || !strip.width) return
        strip.cancelFlick()
        slide.stop()
        const destination = root.selectedIndex * strip.step
        if (animate && slide.duration > 0) {
            slide.to = destination
            slide.start()
        } else {
            strip.contentX = destination
        }
    }
    function applySelected() {
        const theme = root.selected
        if (!theme) return
        Material3.applyTheme(theme.id)
        root.close()
    }
    function chooseAccent(key) {
        const theme = root.selected
        if (!theme || !key) return
        if (theme.id === Material3.presetId) {
            Material3.setDynamicColor(false)
            Material3.setAccent(key)
            return
        }
        root.pendingTheme = theme.id
        root.pendingAccent = key
        Material3.applyTheme(theme.id)
        root.flushAccent()
    }
    function flushAccent() {
        if (!root.pendingAccent || Material3.presetId !== root.pendingTheme) return
        const accents = Material3.accents || []
        let found = false
        for (let i = 0; i < accents.length; i++)
            if (accents[i].key === root.pendingAccent) found = true
        if (!found) return
        const key = root.pendingAccent
        root.pendingAccent = ""
        root.pendingTheme = ""
        Material3.setDynamicColor(false)
        Material3.setAccent(key)
    }

    function remember(id, info) {
        const next = root.themes.filter(t => t.id !== id)
        next.push({ id: id, info: info })
        next.sort((a, b) => (a.info.name || a.id).localeCompare(b.info.name || b.id))
        root.themes = next
        root.selectCurrent()
        if (root.opened) Qt.callLater(root.centerSelected)
    }

    Connections {
        target: Material3
        // Applying a theme resets the accent while the preset loads, so the
        // swatch chosen in the picker is applied after that load finishes.
        function onPresetChanged() { Qt.callLater(root.flushAccent) }
    }

    property real show: opened ? 1 : 0
    Behavior on show {
        NumberAnimation { duration: Material3.durationMedium; easing.type: Easing.OutCubic }
    }

    visible: show > 0.01
    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-themes"
    WlrLayershell.keyboardFocus: root.opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Instantiator {
        model: FolderListModel {
            folder: "file://" + Quickshell.shellPath("themes/presets")
            nameFilters: ["*.json"]
            showDirs: false
        }
        delegate: FileView {
            required property string fileBaseName
            required property string filePath
            path: filePath
            watchChanges: true
            onFileChanged: reload()
            onLoaded: {
                try { root.remember(fileBaseName, JSON.parse(text())) }
                catch (e) { console.warn("theme preset " + fileBaseName + " is not valid JSON: " + e) }
            }
        }
        onObjectRemoved: (index, object) => {
            root.themes = root.themes.filter(t => t.id !== object.fileBaseName)
            root.selectCurrent()
            Qt.callLater(root.centerSelected)
        }
    }

    IpcHandler {
        target: "themes"
        function toggle(): void { root.toggle() }
        function open(): void { root.open() }
        function close(): void { root.close() }
        function apply(id: string): void { Material3.applyTheme(id) }
        function mode(name: string): void { Material3.setThemeMode(name) }
        function toggleMode(): void { Material3.toggleDark() }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.close()
        Rectangle {
            anchors.fill: parent
            color: "#99000000"
            opacity: root.show
        }
    }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: strip.top
        anchors.bottomMargin: Math.min(40, parent.height * 0.04)
        spacing: 14
        opacity: root.show

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.currentName + "  ·  " + root.modeLabel
            color: "white"
            font.family: Material3.fontFamily
            font.pixelSize: 18
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: modeRow.implicitWidth + 8
            height: 34
            radius: 17
            color: "#33ffffff"

            Row {
                id: modeRow
                anchors.centerIn: parent
                spacing: 2
                Repeater {
                    model: root.modes
                    delegate: Rectangle {
                        id: chip
                        required property var modelData
                        readonly property bool on: Material3.themeMode === modelData.id
                        width: chipRow.implicitWidth + 22
                        height: 28
                        radius: 14
                        color: on ? "#e6ffffff" : (chipHover.hovered ? "#22ffffff" : "transparent")

                        Row {
                            id: chipRow
                            anchors.centerIn: parent
                            spacing: 6
                            Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: chip.modelData.icon
                                size: 14
                                color: chip.on ? "#1a1a1a" : "white"
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: chip.modelData.label
                                color: chip.on ? "#1a1a1a" : "white"
                                font.family: Material3.fontFamily
                                font.pixelSize: 13
                            }
                        }
                        HoverHandler { id: chipHover }
                        TapHandler { onTapped: Material3.setThemeMode(chip.modelData.id) }
                    }
                }
            }
        }
    }

    Flickable {
        id: strip
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: Math.min(400, parent.height * 0.48, step * 1.05)
        opacity: root.show
        focus: root.opened
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        maximumFlickVelocity: step * 8
        flickDeceleration: step * 18
        flickableDirection: Flickable.HorizontalFlick
        contentHeight: height
        contentWidth: width + Math.max(0, root.themes.length - 1) * step

        // Scroll in equal steps, but lay out the actual scaled widths in a Row.
        // This keeps the gap constant without feeding card positions back into scale.
        readonly property int step: Math.max(230, Math.min(420, Math.round(width / 6)))
        readonly property real position: contentX / step
        readonly property int pageSize: Math.max(1, Math.floor(width / step))

        function cardWidth(i) {
            const f = Math.min(1, Math.abs(i - position) / 3)
            return Math.round(step * (1 - 0.56 * f * f * (3 - 2 * f)))
        }

        onWidthChanged: Qt.callLater(root.centerSelected)
        onMovementStarted: slide.stop()
        onContentXChanged: {
            if (moving && !slide.running)
                root.selectedIndex = Math.round(position)
        }
        onMovementEnded: if (!slide.running) root.centerSelected(true)

        NumberAnimation {
            id: slide
            target: strip
            property: "contentX"
            duration: Material3.durationMedium
            easing.type: Easing.OutCubic
        }

        MouseArea {
            x: strip.contentX
            width: strip.width
            height: strip.height
            onWheel: wheel => {
                const delta = wheel.angleDelta.y || wheel.angleDelta.x
                if (delta) root.move(delta > 0 ? -1 : 1)
                wheel.accepted = true
            }
        }

        Row {
            spacing: 8
            // Interpolate between adjacent card centers while dragging or animating.
            x: {
                const i = Math.floor(strip.position)
                let offset = strip.cardWidth(i) / 2
                for (let j = 0; j < i; ++j)
                    offset += strip.cardWidth(j) + spacing
                const stride = (strip.cardWidth(i) + strip.cardWidth(i + 1)) / 2 + spacing
                return strip.contentX + strip.width / 2 - offset - (strip.position - i) * stride
            }

            Repeater {
                model: root.themes
                delegate: Item {
                    id: card
                    required property var modelData
                    required property int index
                    readonly property var info: modelData.info
                    readonly property var scheme: (Material3.darkMode ? info.dark : info.light) || info.dark
                    readonly property bool active: index === root.selectedIndex
                    readonly property bool current: modelData.id === Material3.presetId
                    width: strip.cardWidth(index)
                    height: Math.round(strip.height * width / strip.step)
                    y: (strip.height - height) / 2

                    Image {
                        anchors.fill: parent
                        opacity: 0.92
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        smooth: true
                        source: "file://" + Material3.wallpaperOf(card.info, Material3.darkMode)
                        sourceSize.width: strip.step
                        sourceSize.height: strip.height
                    }

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 50
                        color: card.scheme ? card.scheme.surfaceContainer : "#cc000000"

                        Column {
                            anchors.centerIn: parent
                            width: parent.width - 12
                            spacing: 5
                            Text {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                text: (card.info.name || card.modelData.id) + (card.current ? "  ✓" : "")
                                color: card.scheme ? card.scheme.on.surface : "white"
                                elide: Text.ElideRight
                                font.family: Material3.fontFamily
                                font.pixelSize: 13
                            }
                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 4
                                Repeater {
                                    model: card.info.accents || []
                                    delegate: Rectangle {
                                        required property var modelData
                                        width: 9
                                        height: width
                                        radius: width / 2
                                        color: modelData.color
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        visible: card.active
                        color: "transparent"
                        border.width: 2
                        border.color: "#80ffffff"
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        onPositionChanged: mouse => {
                            if (!pressed && !strip.moving && !slide.running)
                                root.selectedIndex = card.index
                        }
                        onClicked: {
                            root.selectedIndex = card.index
                            root.applySelected()
                        }
                    }
                }
            }
        }

        Keys.onPressed: (event) => {
            const k = event.key
            if (k === Qt.Key_Escape) root.close()
            else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) root.applySelected()
            else if (k === Qt.Key_Right || k === Qt.Key_J) root.move(1)
            else if (k === Qt.Key_Left || k === Qt.Key_K) root.move(-1)
            else if (k === Qt.Key_L) Material3.setThemeMode("light")
            else if (k === Qt.Key_D && (event.modifiers & Qt.ShiftModifier)) Material3.setThemeMode("dark")
            else if (k === Qt.Key_D || k === Qt.Key_PageDown) root.move(strip.pageSize)
            else if (k === Qt.Key_U || k === Qt.Key_PageUp) root.move(-strip.pageSize)
            else if (k === Qt.Key_A) Material3.setThemeMode("auto")
            else return
            event.accepted = true
        }
    }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: strip.bottom
        anchors.topMargin: Math.min(40, parent.height * 0.04)
        width: Math.min(parent.width - 80, 920)
        spacing: 10
        opacity: root.show

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.selected ? (root.selected.info.name || root.selected.id) : ""
            color: "white"
            font.family: Material3.fontFamily
            font.pixelSize: 20
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: root.selected ? (root.selected.info.description || "") : ""
            color: "#ccffffff"
            font.family: Material3.fontFamily
            font.pixelSize: 13
        }
        Text {
            width: parent.width
            visible: !!(root.selected && root.selected.info.dynamicColor
                && (root.selected.id !== Material3.presetId || Material3.dynamicColor))
            horizontalAlignment: Text.AlignHCenter
            text: "Accent comes from the wallpaper while dynamic color is on. Pick a swatch to use that color instead."
            color: "#ccffffff"
            font.family: Material3.fontFamily
            font.pixelSize: 12
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            scale: Math.min(1, parent.width / Math.max(1, implicitWidth))
            spacing: 8
            Repeater {
                model: root.selected ? (root.selected.info.accents || []) : []
                delegate: Rectangle {
                    id: swatch
                    required property var modelData
                    readonly property bool chosen: root.selected
                        && root.selected.id === Material3.presetId
                        && !Material3.dynamicColor
                        && modelData.key === Material3.accentKey
                    width: swatchLabel.implicitWidth + 28
                    height: 28
                    radius: 14
                    color: "#33ffffff"
                    border.width: chosen ? 2 : 1
                    border.color: chosen ? "white" : "#55ffffff"

                    Row {
                        anchors.centerIn: parent
                        spacing: 6
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 12
                            height: 12
                            radius: 6
                            color: swatch.modelData.color
                        }
                        Text {
                            id: swatchLabel
                            anchors.verticalCenter: parent.verticalCenter
                            text: swatch.modelData.name
                            color: "white"
                            font.family: Material3.fontFamily
                            font.pixelSize: 12
                        }
                    }
                    TapHandler { onTapped: root.chooseAccent(swatch.modelData.key) }
                }
            }
        }
    }
}
