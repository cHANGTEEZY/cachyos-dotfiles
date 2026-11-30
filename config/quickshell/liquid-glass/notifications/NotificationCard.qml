import QtQuick
import Quickshell
import "../components"
import "../themes"
import "../services"

// Shared notification delegate — used both for the centered popup toast
// (mode: "popup") and the Shade's persistent list (mode: "list").
//
// Styled as a cut panel: urgency is a lit rule down the leading edge rather
// than a coloured dot, which is both readable at a glance in a stack and
// consistent with how "live" is marked everywhere else in the shell. Collapsed shows app icon, header (name + relative time),
// summary, body, and an optional large icon/avatar; expanding reveals the
// full body, action buttons, and an inline-reply field when supported.
Item {
    id: root

    required property var entry
    property string mode: "list"   // "popup" | "list"

    // entry.image may be a real URL/path or a bare icon name (notify-send -i
    // sets the image hint from the icon name). A bare name has to go through
    // the icon-theme provider, and either form can fail to load — Qt then
    // paints its magenta/black "broken image" tile, which looked like a
    // corrupt thumbnail in the toast. Resolve names to an icon URL, and let
    // the avatar hide itself on load failure (_avatarBroken) rather than
    // trusting a lookup that can't see the theme.
    readonly property string _avatarSource: {
        const img = entry.image
        if (!img) return ""
        if (/^([a-z]+:|\/)/.test(img)) return img
        return Quickshell.hasThemeIcon(img) ? Quickshell.iconPath(img) : ""
    }
    property bool _avatarBroken: false
    onEntryChanged: _avatarBroken = false
    readonly property bool _avatarVisible: _avatarSource !== "" && !_avatarBroken
    readonly property bool expandable: mode === "list"
        && (entry.body.length > 0 || entry.actions.length > 0 || entry.hasInlineReply)
    readonly property bool expanded: mode === "popup" ? false : entry.expanded

    signal dismissRequested()

    width: parent ? parent.width : 0
    implicitHeight: surface.implicitHeight

    Behavior on implicitHeight {
        enabled: root.mode === "list"
        NumberAnimation { duration: Material3.durationMedium; easing.type: Easing.OutCubic }
    }

    Surface {
        id: surface
        width: parent.width
        implicitHeight: column.implicitHeight + 24
        radius: Material3.shapeSM
        restColor: Material3.surfaceContainerHigh
        borderColorRest: root.entry.urgency === 2
            ? Material3.error : Material3.outlineVariant

        StateLayer {
            visible: root.expandable
            radius: surface.radius
            color: Material3.on.surface
            onTapped: NotificationStore.setExpanded(root.entry, !root.entry.expanded)
        }

        Column {
            id: column
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 12
            spacing: 8

            // ── Collapsed row: icon, header/summary/body, avatar, chevron ──
            Row {
                width: parent.width
                spacing: 10

                // Urgency rule — full-height on the leading edge.
                Rectangle {
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: 2
                    radius: 0
                    color: Material3.urgencyColor(root.entry.urgency)
                }

                Icon {
                    anchors.verticalCenter: root._avatarVisible ? undefined : parent.verticalCenter
                    anchors.top: root._avatarVisible ? parent.top : undefined
                    name: "notifications"
                    size: 18
                    color: Material3.on.surfaceVariant
                }

                Column {
                    width: parent.width - 8 - 18 - (root._avatarVisible ? 40 : 0)
                        - (root.expandable ? 28 : 0) - parent.spacing * (root._avatarVisible ? 3 : 2)
                    spacing: 2

                    Row {
                        width: parent.width
                        spacing: 6

                        Text {
                            text: root.entry.appName.toUpperCase()
                            color: Material3.urgencyColor(root.entry.urgency)
                            font.family: Material3.fontFamilyMono
                            font.pixelSize: Material3.labelSize
                            font.weight: Font.Bold
                            font.letterSpacing: 1.1
                            elide: Text.ElideRight
                        }
                        Text {
                            text: "· " + root._relativeTime
                            color: Material3.on.surfaceVariant
                            font.family: Material3.fontFamilyMono
                            font.pixelSize: Material3.labelSize
                        }
                        // Unread indicator — square, matching the shell's
                        // hard-edged vocabulary.
                        Rectangle {
                            visible: !root.entry.read
                            anchors.verticalCenter: parent.verticalCenter
                            width: 5
                            height: 5
                            radius: 0
                            color: Material3.primary
                        }
                    }

                    Text {
                        width: parent.width
                        text: root.entry.summary
                        color: Material3.on.surface
                        font.family: Material3.fontFamilyMono
                        font.pixelSize: Material3.bodySize
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                    Text {
                        width: parent.width
                        visible: text.length > 0
                        text: root.entry.body
                        color: Material3.on.surfaceVariant
                        font.family: Material3.fontFamily
                        font.pixelSize: Material3.bodySize
                        wrapMode: Text.WordWrap
                        elide: Text.ElideRight
                        maximumLineCount: root.expanded ? 0 : 2
                        textFormat: Text.PlainText
                    }
                }

                Rectangle {
                    visible: root._avatarVisible
                    anchors.verticalCenter: parent.verticalCenter
                    width: 40
                    height: 40
                    radius: Material3.shapeMD
                    clip: true
                    color: "transparent"

                    Image {
                        anchors.fill: parent
                        source: root._avatarSource
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        // A failed icon-provider request resolves as Ready with a
                        // null source size rather than Error, so check both.
                        onStatusChanged: {
                            if (status === Image.Error
                                || (status === Image.Ready && sourceSize.width === 0))
                                root._avatarBroken = true
                        }
                    }
                }

                IconButton {
                    visible: root.expandable
                    anchors.top: parent.top
                    iconName: root.entry.expanded ? "expand_less" : "expand_more"
                    diameter: 28
                    accent: Material3.on.surfaceVariant
                    onClicked: NotificationStore.setExpanded(root.entry, !root.entry.expanded)
                }
            }

            // ── Expanded region: actions + inline reply ──
            Item {
                id: expansion
                width: parent.width
                clip: true
                implicitHeight: root.expanded ? expansionContent.implicitHeight : 0
                // A zero-height but visible child still earns the Column's
                // spacing, which padded the card and pushed the collapsed row
                // (most visibly the 40px avatar) above the card's centre.
                // Stays visible while collapsing so the animation still plays.
                visible: implicitHeight > 0

                Behavior on implicitHeight {
                    NumberAnimation { duration: Material3.durationMedium; easing.type: Easing.OutCubic }
                }

                Column {
                    id: expansionContent
                    width: parent.width
                    spacing: 10
                    topPadding: 4

                    // Action buttons
                    Flow {
                        width: parent.width
                        spacing: 8
                        visible: root.entry.actions.length > 0

                        Repeater {
                            model: root.entry.actions

                            delegate: Item {
                                id: actionItem
                                required property var modelData
                                width: actionLabel.implicitWidth + 28
                                height: 32

                                Surface {
                                    anchors.fill: parent
                                    radius: Material3.shapeFull
                                    restColor: Material3.surfaceContainerHighest
                                    borderColorRest: Material3.outlineVariant

                                    StateLayer {
                                        radius: parent.radius
                                        color: Material3.on.surfaceVariant
                                        onTapped: NotificationStore.invokeAction(root.entry, actionItem.modelData)
                                    }

                                    Text {
                                        id: actionLabel
                                        anchors.centerIn: parent
                                        text: actionItem.modelData.text
                                        color: Material3.on.surfaceVariant
                                        font.family: Material3.fontFamily
                                        font.pixelSize: Material3.labelSize
                                    }
                                }
                            }
                        }
                    }

                    // Inline reply
                    Row {
                        width: parent.width
                        spacing: 8
                        visible: root.entry.hasInlineReply

                        Surface {
                            width: parent.width - 36 - parent.spacing
                            height: 36
                            radius: Material3.shapeFull
                            restColor: Material3.surfaceContainerHighest

                            TextInput {
                                id: replyInput
                                anchors.fill: parent
                                anchors.leftMargin: 14
                                anchors.rightMargin: 14
                                verticalAlignment: TextInput.AlignVCenter
                                color: Material3.on.surface
                                font.family: Material3.fontFamily
                                font.pixelSize: Material3.bodySize
                                clip: true

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: replyInput.text.length === 0
                                    text: root.entry.inlineReplyPlaceholder !== ""
                                          ? root.entry.inlineReplyPlaceholder : "Type your message…"
                                    color: Material3.on.surfaceVariant
                                    font.family: Material3.fontFamily
                                    font.pixelSize: Material3.bodySize
                                }

                                Keys.onReturnPressed: sendBtn.send()
                            }
                        }

                        IconButton {
                            id: sendBtn
                            iconName: "send"
                            diameter: 36
                            accent: Material3.primary
                            function send() {
                                if (replyInput.text.length === 0) return
                                NotificationStore.sendInlineReply(root.entry, replyInput.text)
                                replyInput.text = ""
                            }
                            onClicked: send()
                        }
                    }

                    // Dismiss
                    Row {
                        width: parent.width
                        layoutDirection: Qt.RightToLeft

                        IconButton {
                            iconName: "close"
                            diameter: 32
                            accent: Material3.on.surfaceVariant
                            onClicked: {
                                root.dismissRequested()
                                NotificationStore.dismiss(root.entry)
                            }
                        }
                    }
                }
            }
        }
    }

    // ── Relative timestamp, recomputed periodically ──
    property string _relativeTime: _formatRelative(entry.time)

    function _formatRelative(ts) {
        const diffSec = Math.max(0, Math.floor((Date.now() - ts) / 1000))
        if (diffSec < 60) return "now"
        const diffMin = Math.floor(diffSec / 60)
        if (diffMin < 60) return diffMin + "m"
        const diffHour = Math.floor(diffMin / 60)
        if (diffHour < 24) return diffHour + "h"
        return Math.floor(diffHour / 24) + "d"
    }

    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: root._relativeTime = root._formatRelative(root.entry.time)
    }
}
