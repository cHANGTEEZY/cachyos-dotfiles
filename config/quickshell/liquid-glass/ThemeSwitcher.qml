import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import "components"
import "themes"

// Theme gallery, opened with Super+Shift+T. Each card is drawn in that theme's
// own colours over its wallpaper, for the mode in use. Enter or a click applies
// the theme everywhere (shell, wallpaper, terminal, apps); L, D and A switch
// between light, dark and automatic.
PanelWindow {
    id: root

    property bool opened: false
    property int selectedIndex: 0
    // { id, info } per file in themes/presets, sorted by name.
    property var themes: []
    readonly property int columns: 3
    readonly property int tileHeight: 170
    readonly property var modes: [
        { id: "light", label: "Light", icon: "light_mode" },
        { id: "dark", label: "Dark", icon: "dark_mode" },
        { id: "auto", label: "Auto", icon: "schedule" }
    ]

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
        root.reveal()
        card.forceActiveFocus()
    }
    function close() { root.opened = false }
    function toggle() { if (root.opened) root.close(); else root.open() }

    function selectCurrent() {
        const i = root.themes.findIndex(t => t.id === Material3.presetId)
        root.selectedIndex = i < 0 ? 0 : i
    }
    function move(delta) {
        const n = root.themes.length
        if (n) root.selectedIndex = (root.selectedIndex + delta + n) % n
    }
    function applySelected() {
        const theme = root.themes[root.selectedIndex]
        if (!theme) return
        Material3.applyTheme(theme.id)
        root.close()
    }

    function remember(id, info) {
        const next = root.themes.filter(t => t.id !== id)
        next.push({ id: id, info: info })
        next.sort((a, b) => (a.info.name || a.id).localeCompare(b.info.name || b.id))
        root.themes = next
        root.selectCurrent()
    }

    // Scrolls the gallery just far enough to show the selected card.
    function reveal() {
        const top = Math.floor(root.selectedIndex / root.columns) * (root.tileHeight + grid.spacing)
        const bottom = top + root.tileHeight
        if (top < gallery.contentY) gallery.contentY = top
        else if (bottom > gallery.contentY + gallery.height) gallery.contentY = bottom - gallery.height
    }
    onSelectedIndexChanged: reveal()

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
        onObjectRemoved: (index, object) =>
            root.themes = root.themes.filter(t => t.id !== object.fileBaseName)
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
        onPressed: root.close()
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(root.width - 80, 1080)
        height: content.implicitHeight + 40
        radius: Material3.glassRadius(22)
        color: Material3.glassTint
        border.width: 1
        border.color: Material3.glassBorder
        opacity: root.show
        scale: 0.96 + 0.04 * root.show
        focus: root.opened

        Glass { screen: root.screen; follow: root.show }
        MouseArea { anchors.fill: parent }

        Keys.onPressed: (event) => {
            const k = event.key
            if (k === Qt.Key_Escape) root.close()
            else if (k === Qt.Key_Return || k === Qt.Key_Enter) root.applySelected()
            else if (k === Qt.Key_Right || k === Qt.Key_Tab) root.move(1)
            else if (k === Qt.Key_Left || k === Qt.Key_Backtab) root.move(-1)
            else if (k === Qt.Key_Down) root.move(root.columns)
            else if (k === Qt.Key_Up) root.move(-root.columns)
            else if (k === Qt.Key_L) Material3.setThemeMode("light")
            else if (k === Qt.Key_D) Material3.setThemeMode("dark")
            else if (k === Qt.Key_A) Material3.setThemeMode("auto")
            else return
            event.accepted = true
        }

        Column {
            id: content
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 20
            spacing: 14

            Item {
                width: parent.width
                height: 30

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Themes"
                    color: Material3.glassInk
                    font.family: Material3.fontFamily
                    font.pixelSize: 18
                    font.weight: Font.DemiBold
                }

                Rectangle {
                    anchors.right: parent.right
                    width: modeRow.implicitWidth + 6
                    height: 30
                    radius: Material3.glassRadius(10)
                    color: Material3.glassFill(0.08)

                    Row {
                        id: modeRow
                        anchors.centerIn: parent
                        Repeater {
                            model: root.modes
                            delegate: Rectangle {
                                id: chip
                                required property var modelData
                                readonly property bool on: Material3.themeMode === modelData.id
                                width: chipRow.implicitWidth + 22
                                height: 24
                                radius: Material3.glassRadius(8)
                                color: on ? Material3.primary : Material3.glassFill(chipHover.hovered ? 0.1 : 0)

                                Row {
                                    id: chipRow
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Icon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        name: chip.modelData.icon
                                        size: 13
                                        color: chip.on ? Material3.on.primary : Material3.glassInk
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: chip.modelData.label
                                        color: chip.on ? Material3.on.primary : Material3.glassInk
                                        font.family: Material3.fontFamily
                                        font.pixelSize: 12
                                    }
                                }
                                HoverHandler { id: chipHover }
                                TapHandler { onTapped: Material3.setThemeMode(chip.modelData.id) }
                            }
                        }
                    }
                }
            }

            // As tall as its themes until they no longer fit the screen, then it scrolls.
            Flickable {
                id: gallery
                width: parent.width
                height: Math.min(grid.implicitHeight, Math.max(root.tileHeight, root.height - 260))
                contentHeight: grid.implicitHeight
                boundsBehavior: Flickable.StopAtBounds
                interactive: contentHeight > height
                clip: true
                onHeightChanged: root.reveal()

                Grid {
                    id: grid
                    width: parent.width
                    columns: root.columns
                    spacing: 14

                    Repeater {
                        model: root.themes
                        delegate: Item {
                            id: tile
                            required property var modelData
                            required property int index
                            readonly property var info: modelData.info
                            readonly property var scheme: (Material3.darkMode ? info.dark : info.light) || info.dark
                            readonly property bool active: index === root.selectedIndex
                            readonly property bool current: modelData.id === Material3.presetId
                            width: Math.floor((grid.width - (root.columns - 1) * grid.spacing) / root.columns)
                            height: root.tileHeight

                            ClippingRectangle {
                                anchors.fill: parent
                                // The card has the corners its theme will give the glass.
                                radius: Math.round(16 * (tile.info.glassRadius || 1))
                                color: tile.scheme.surface

                                Image {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.bottom: strip.top
                                    source: "file://" + Material3.wallpaperOf(tile.info, Material3.darkMode)
                                    sourceSize.width: 900
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    smooth: true
                                }
                                Rectangle {
                                    id: strip
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    height: 46
                                    color: tile.scheme.surfaceContainer

                                    Text {
                                        anchors.left: parent.left
                                        anchors.leftMargin: 14
                                        anchors.right: dots.left
                                        anchors.rightMargin: 8
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: (tile.info.name || tile.modelData.id) + (tile.current ? "  ✓" : "")
                                        color: tile.scheme.on.surface
                                        elide: Text.ElideRight
                                        font.family: Material3.fontFamily
                                        font.pixelSize: 13
                                        font.weight: Font.Medium
                                    }
                                    Row {
                                        id: dots
                                        anchors.right: parent.right
                                        anchors.rightMargin: 14
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 5
                                        Repeater {
                                            model: ["primary", "secondary", "tertiary", "success", "error"]
                                            delegate: Rectangle {
                                                required property string modelData
                                                width: 12
                                                height: 12
                                                radius: 6
                                                color: tile.scheme[modelData]
                                            }
                                        }
                                    }
                                }
                            }
                            Rectangle {
                                anchors.fill: parent
                                radius: Math.round(16 * (tile.info.glassRadius || 1))
                                color: "transparent"
                                border.width: tile.active ? 3 : 1
                                border.color: tile.active ? Material3.primary : Material3.glassBorder
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    root.selectedIndex = tile.index
                                    root.applySelected()
                                }
                            }
                        }
                    }
                }
            }

            Text {
                width: parent.width
                elide: Text.ElideRight
                color: Material3.glassDim
                font.family: Material3.fontFamily
                font.pixelSize: 12
                text: {
                    const theme = root.themes[root.selectedIndex]
                    return theme ? theme.info.description || "" : ""
                }
            }
        }
    }
}
