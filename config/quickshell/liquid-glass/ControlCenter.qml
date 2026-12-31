import QtQuick
import Quickshell
import "controlcenter"
import "controlcenter/components"
import "components"
import "themes"

// Standalone "Control Center" settings app — a regular floating window (not
// layer-shell chrome) with a custom titlebar, grouped left-rail navigation
// and a routed content pane covering all 10 settings sections.
//
// Shares the shell's neon-noir language: near-black grounds, hard edges,
// monospace type, cyan for live values and magenta for framing chrome.
//
// Lives at the top level (rather than under controlcenter/) so its
// config-folder root is the shell root — letting it import the shared
// `components`/`themes`/`services` directories Quickshell otherwise
// refuses to load from outside the launched file's directory.
FloatingWindow {
    id: window

    title: "Control Center"
    minimumSize: Qt.size(880, 560)
    implicitWidth: 1080
    implicitHeight: 700
    // Editorial themes: translucent, so Hyprland's blur turns the window
    // into frosted glass.
    readonly property bool editorial: Material3.chromeEdges
    color: editorial ? Material3.withAlpha(Material3.surface, 0.8) : Material3.surface

    readonly property var nav: [
        {
            group: "Personalization",
            items: [
                { id: "appearance", label: "Appearance",   icon: "palette" },
                { id: "display",    label: "Display",      icon: "monitor" },
                { id: "sound",      label: "Sound",        icon: "volume_up" },
                { id: "bar",        label: "Bar & Widgets",icon: "tune" },
            ]
        },
        {
            group: "Input & shortcuts",
            items: [
                { id: "keybindings", label: "Keybindings", icon: "keyboard" },
                { id: "input",       label: "Input",       icon: "mouse" },
                { id: "workspaces",  label: "Workspaces",  icon: "apps" },
            ]
        },
        {
            group: "System",
            items: [
                { id: "notifications", label: "Notifications", icon: "notifications" },
                { id: "power",         label: "Power",         icon: "battery_full" },
                { id: "network",       label: "Network",       icon: "wifi" },
            ]
        },
    ]

    property string currentId: "appearance"
    // Editorial: the home grid shows until a tile opens a section.
    property bool detailOpen: false
    readonly property string sectionLabel: {
        for (const g of nav) for (const it of g.items) if (it.id === currentId) return it.label
        return ""
    }
    property string searchText: ""

    Rectangle {
        anchors.fill: parent
        color: window.editorial ? "transparent" : Material3.surface
    }

    Column {
        anchors.fill: parent
        spacing: 0

        TitleBar {
            id: titleBar
            visible: !window.editorial
            window: window
            width: parent.width
            onSearchChanged: (text) => window.searchText = text
        }

        // Editorial: no title bar, just the filter, centred above the grid.
        Item {
            id: filterHeader
            visible: window.editorial
            width: parent.width
            height: 64
            Row {
                anchors.left: parent.left
                anchors.leftMargin: 18
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: 6
                spacing: 10
                opacity: window.detailOpen ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Material3.durationMedium } }
                IconButton {
                    iconName: "chevron_left"
                    diameter: 36
                    edgeRest: 0.32
                    accent: Material3.on.surface
                    anchors.verticalCenter: parent.verticalCenter
                    onClicked: {
                        if (window._displayConfirmOpen)
                            window._activePane.activeItem.revertMonitor()
                        window.detailOpen = false
                    }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: window.sectionLabel
                    color: Material3.on.surface
                    font.family: Material3.fontFamily
                    font.pixelSize: Material3.titleSize
                }
            }
            MTextField {
                id: filter
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 6
                width: Math.min(420, parent.width - 48)
                placeholder: "Filter settings"
                masked: false
                focus: window.editorial
                onTextChanged: window.searchText = text
            }
        }

        Row {
            visible: !window.editorial
            width: parent.width
            height: parent.height - (window.editorial ? filterHeader.height : titleBar.height)
            spacing: 0

            NavDrawer {
                id: navDrawer
                height: parent.height
                nav: window.nav
                currentId: window.currentId
                filterText: window.searchText
                onSelected: (id) => window.currentId = id
            }

            ContentPane {
                id: sidePane
                width: parent.width - navDrawer.width
                height: parent.height
                currentId: window.currentId
            }
        }

        // ── Editorial: bento home, with sections sliding in over it ──
        Item {
            visible: window.editorial
            width: parent.width
            height: parent.height - (window.editorial ? filterHeader.height : titleBar.height)
            clip: true

            BentoHome {
                id: home
                width: parent.width
                height: parent.height
                filterText: window.searchText
                // Slides away to the left while a section is open.
                x: window.detailOpen ? -width * 0.25 : 0
                opacity: window.detailOpen ? 0 : 1
                visible: opacity > 0.01
                Behavior on x { SpringAnimation { spring: 3.2; damping: 0.4; epsilon: 0.3 } }
                Behavior on opacity { NumberAnimation { duration: Material3.durationMedium } }
                onOpened: (id) => { window.currentId = id; window.detailOpen = true }
            }

            // The open section, in place of the home: it slides in from the
            // right, with the back button in the header above.
            ContentPane {
                id: detailPane
                width: parent.width
                height: parent.height
                currentId: window.currentId
                x: window.detailOpen ? 0 : width * 0.3
                opacity: window.detailOpen ? 1 : 0
                visible: opacity > 0.01
                Behavior on x { SpringAnimation { spring: 3.2; damping: 0.4; epsilon: 0.3 } }
                Behavior on opacity { NumberAnimation { duration: Material3.durationMedium } }
            }
        }
    }

    readonly property var _activePane: window.editorial ? detailPane : sidePane
    readonly property bool _displayConfirmOpen: !!(_activePane.activeItem && _activePane.activeItem.confirmOpen)

    Shortcut {
        enabled: window._displayConfirmOpen
        sequences: ["Return", "Enter"]
        onActivated: window._activePane.activeItem.keepAndApply()
    }

    onDetailOpenChanged: {
        // The detail pane stays loaded while the home page is visible.
        if (detailOpen && currentId === "display" && detailPane.activeItem)
            detailPane.activeItem.refreshMonitors()
        if (!detailOpen && detailPane.activeItem && detailPane.activeItem.revertAllPendingDetached)
            detailPane.activeItem.revertAllPendingDetached()
    }

    // Closing the window ends this process. Otherwise it would keep running
    // invisibly, pile up with every Super+I, and reopen its window whenever
    // the config files change (hot reload).
    // (Qt.quit() has no receiver in Quickshell, so the process ends itself.)
    onClosed: {
        if (_activePane.activeItem && _activePane.activeItem.revertAllPendingDetached)
            _activePane.activeItem.revertAllPendingDetached()
        Quickshell.execDetached(["kill", String(Quickshell.processId)])
    }

    // Esc reverts a pending display confirmation first, otherwise steps back
    // from an editorial section to the home grid.
    Shortcut {
        enabled: window._displayConfirmOpen || (window.editorial && window.detailOpen)
        sequence: "Escape"
        onActivated: {
            if (window._displayConfirmOpen)
                window._activePane.activeItem.revertMonitor()
            else
                window.detailOpen = false
        }
    }
}
