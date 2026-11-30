import QtQuick
import "../../components"
import "../../themes"
import "../components"
import "../../services"

Flickable {
    id: root
    contentWidth: width
    contentHeight: col.implicitHeight + 48
    clip: true

    readonly property var positionKeys: ["top-center", "top-right", "bottom-right"]
    readonly property var positionNames: ["Top center", "Top right", "Bottom right"]

    Column {
        id: col
        x: 24; y: 24
        width: root.width - 48
        spacing: 20

        SectionHeader {
            width: parent.width
            eyebrow: "Shell"
            title: "Notifications"
            description: "Do Not Disturb, popup placement and per-app filtering."
        }

        SettingsSection {
            title: "Do Not Disturb"
            SettingsRow {
                label: "Do Not Disturb"
                description: "Suppress popup toasts — notifications still land in the Shade's list."
                MSwitch {
                    checked: DndStore.active
                    onToggled: (c) => DndStore.setActive(c)
                }
            }
        }

        SettingsSection {
            title: "Popups"
            SettingsRow {
                label: "Position"
                description: "Where toasts appear on screen."
                MSelect {
                    options: root.positionNames
                    currentIndex: Math.max(0,
                        root.positionKeys.indexOf(NotificationStore.popupPosition))
                    onSelected: (i) => NotificationStore.setPosition(root.positionKeys[i])
                }
            }

            LabeledSlider {
                id: dismissSlider
                width: parent.width
                label: "Auto-dismiss after"
                // 1..15s. Critical notifications ignore this and persist.
                valueText: Math.round(1 + dismissSlider.value * 14) + "s"
                value: (NotificationStore.dismissSeconds - 1) / 14
                onCommitted: (v) => NotificationStore.setDismiss(1 + v * 14)
            }
        }

        SettingsSection {
            title: "App permissions"

            // Populated from apps that have actually sent notifications, so
            // the list reflects this machine rather than four hardcoded names.
            Text {
                visible: NotificationStore.knownApps.length === 0
                text: "// no apps have sent notifications yet"
                color: Material3.outline
                font.family: Material3.fontFamilyMono
                font.pixelSize: Material3.labelSize
            }

            Repeater {
                model: NotificationStore.knownApps

                delegate: SettingsRow {
                    id: appRow
                    required property string modelData
                    width: parent.width
                    label: appRow.modelData
                    description: NotificationStore.isMuted(appRow.modelData)
                        ? "Muted — still collected in the list, no popup"
                        : "Popups allowed"

                    MSwitch {
                        checked: !NotificationStore.isMuted(appRow.modelData)
                        onToggled: (c) => NotificationStore.setMuted(appRow.modelData, !c)
                    }
                }
            }
        }
    }
}
