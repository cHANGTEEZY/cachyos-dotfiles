import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "../services"
import "../themes"

// World clock, opened from the menu bar's date. The home clock sits on top,
// then every saved city at the same instant: now, or a home time typed into
// the compare field. Cities are added from the built-in list and saved by
// the WorldClock service.
PanelWindow {
    id: panel

    property bool open: false
    // Distance from the top of the screen to the card, set by the bar.
    property real topOffset: 38
    signal closeRequested()

    // How far open the card is, 0..1. It grows out of the date and fades in,
    // and the window stays up until it has gone back.
    property real show: open ? 1 : 0
    Behavior on show {
        NumberAnimation { duration: Material3.durationMedium; easing.type: Easing.OutCubic }
    }

    property bool adding: false
    readonly property var matches: adding ? WorldClock.search(addField.text) : []
    readonly property bool comparing: WorldClock.compareAt !== ""

    readonly property color ink: Material3.glassInk
    readonly property color dim: Material3.glassDim

    function dayWord(day) {
        return day < 0 ? "Yesterday" : day > 0 ? "Tomorrow" : "Today"
    }

    // 195 → "+3h 15m", -645 → "−10h 45m".
    function aheadText(diff) {
        if (diff === 0) return "Same time"
        const minutes = Math.abs(diff)
        const parts = []
        if (minutes >= 60) parts.push(Math.floor(minutes / 60) + "h")
        if (minutes % 60 > 0) parts.push(minutes % 60 + "m")
        return (diff > 0 ? "+" : "\u2212") + parts.join(" ")
    }

    function stopAdding() {
        adding = false
        addField.text = ""
        card.forceActiveFocus()
    }

    function choose(place) {
        WorldClock.add(place)
        stopAdding()
    }

    onOpenChanged: {
        if (open) {
            WorldClock.refresh()
            WorldClock.refreshWeather(false)
            card.forceActiveFocus()
        } else {
            // Closing returns to the live clock.
            adding = false
            addField.text = ""
            compareField.text = ""
        }
    }

    visible: show > 0.01
    anchors.top: true
    anchors.left: true
    anchors.right: true
    anchors.bottom: true
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-shade"
    // Exclusive, like the launcher: the panel has text fields, and typing
    // should reach them as soon as it opens.
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
        onDateChanged: if (panel.open) WorldClock.refresh()
    }

    // Inline components cannot see this file's ids, so they carry their own
    // colors instead of reading them off the panel.
    component Field: Rectangle {
        id: field
        property alias text: input.text
        property string placeholder: ""
        property string iconName: "search"
        // Room kept clear on the right for a button placed over the field.
        property real rightInset: 10
        property bool lit: false
        signal accepted()

        function focusInput() { input.forceActiveFocus() }

        height: 32
        radius: Material3.glassRadius(10)
        color: Material3.glassFill(0.08)
        border.width: 1
        border.color: field.lit ? Material3.primary
            : input.activeFocus ? Material3.glassFill(0.32) : Material3.glassFill(0.08)

        Icon {
            id: fieldIcon
            anchors.left: parent.left
            anchors.leftMargin: 9
            anchors.verticalCenter: parent.verticalCenter
            name: field.iconName
            size: 15
            color: Material3.glassDim
        }

        TextInput {
            id: input
            anchors.left: fieldIcon.right
            anchors.leftMargin: 7
            anchors.right: parent.right
            anchors.rightMargin: field.rightInset
            anchors.verticalCenter: parent.verticalCenter
            color: Material3.glassInk
            font.family: Material3.fontFamily
            font.pixelSize: 13
            selectionColor: Material3.primary
            selectedTextColor: Material3.on.primary
            selectByMouse: true
            clip: true
            onAccepted: field.accepted()

            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: input.text.length === 0
                text: field.placeholder
                color: Material3.glassFill(0.4)
                font: input.font
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: panel.closeRequested()
    }

    Rectangle {
        id: card
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: panel.topOffset
        anchors.rightMargin: 10
        width: 340
        height: body.implicitHeight + 28
        radius: Material3.glassRadius(20)
        color: Material3.glassTint
        border.width: 1
        border.color: Material3.glassBorder
        opacity: panel.show
        scale: 0.94 + 0.06 * panel.show
        transformOrigin: Item.TopRight

        Glass { screen: panel.screen; follow: panel.show }

        // Keys typed into either field pass through here on their way up.
        focus: true
        Keys.onEscapePressed: panel.adding ? panel.stopAdding() : panel.closeRequested()

        // A click on the card leaves whichever field was being typed in.
        MouseArea {
            anchors.fill: parent
            onClicked: card.forceActiveFocus()
        }

        Column {
            id: body
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 14
            spacing: 12

            // ── Home clock ───────────────────────────────────────
            Column {
                width: parent.width
                spacing: 1

                Text {
                    text: WorldClock.homeName + (panel.comparing ? " \u00b7 compare time" : "")
                    color: panel.comparing ? Material3.primary : panel.dim
                    font.family: Material3.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.Medium
                }

                Row {
                    id: homeTime
                    readonly property var parts: (panel.comparing && WorldClock.home.time !== ""
                        ? WorldClock.home.time
                        : Qt.formatTime(clock.date, "h:mm AP")).split(" ")
                    spacing: 6

                    Text {
                        id: homeDigits
                        text: homeTime.parts[0] || ""
                        color: panel.ink
                        font.family: Material3.fontFamily
                        font.pixelSize: 40
                        font.weight: Font.Light
                    }
                    Text {
                        anchors.baseline: homeDigits.baseline
                        text: homeTime.parts[1] || ""
                        color: panel.dim
                        font.family: Material3.fontFamily
                        font.pixelSize: 15
                        font.weight: Font.Medium
                    }
                }

                Text {
                    text: Qt.formatDate(clock.date, "dddd, MMMM d")
                    color: Material3.glassDim
                    font.family: Material3.fontFamily
                    font.pixelSize: 12
                }
            }

            // ── Compare a time ───────────────────────────────────
            Field {
                id: compareField
                width: parent.width
                iconName: "schedule"
                placeholder: "Compare a time, like 9:30 pm"
                rightInset: text !== "" ? 54 : 10
                lit: panel.comparing
                // Text that is not a time yet leaves the last comparison up.
                onTextChanged: {
                    if (text.trim() === "") {
                        WorldClock.setCompare("")
                        return
                    }
                    const time = WorldClock.parseTime(text)
                    if (time !== "") WorldClock.setCompare(time)
                }

                Rectangle {
                    visible: compareField.text !== ""
                    anchors.right: parent.right
                    anchors.rightMargin: 5
                    anchors.verticalCenter: parent.verticalCenter
                    width: 44
                    height: 22
                    radius: Material3.glassRadius(7)
                    color: Material3.glassFill(nowHover.hovered ? 0.24 : 0.14)

                    Text {
                        anchors.centerIn: parent
                        text: "Now"
                        color: panel.ink
                        font.family: Material3.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.Medium
                    }
                    HoverHandler { id: nowHover }
                    TapHandler {
                        onTapped: {
                            compareField.text = ""
                            card.forceActiveFocus()
                        }
                    }
                }
            }

            // ── Saved cities ─────────────────────────────────────
            Flickable {
                visible: WorldClock.cities.length > 0
                width: parent.width
                // Five rows show at once; a longer list scrolls.
                height: Math.min(contentHeight, 250)
                contentHeight: cityList.implicitHeight
                boundsBehavior: Flickable.StopAtBounds
                clip: true

                Column {
                    id: cityList
                    width: parent.width

                    Repeater {
                        model: WorldClock.cities

                        delegate: Item {
                            id: cityRow
                            required property var modelData
                            required property int index
                            readonly property var zone: WorldClock.zones[modelData.tz] || null
                            readonly property var wx: WorldClock.weatherFor(modelData)

                            width: cityList.width
                            height: 50

                            Rectangle {
                                visible: cityRow.index > 0
                                width: parent.width
                                height: 1
                                color: Material3.glassFill(0.08)
                            }

                            Column {
                                anchors.left: parent.left
                                anchors.right: cityClock.left
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2

                                Text {
                                    width: parent.width
                                    text: cityRow.modelData.name
                                    color: panel.ink
                                    font.family: Material3.fontFamily
                                    font.pixelSize: 13
                                    font.weight: Font.Medium
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                }
                                Text {
                                    width: parent.width
                                    text: !cityRow.zone ? ""
                                        : !cityRow.zone.ok ? "Unknown timezone"
                                        : panel.dayWord(cityRow.zone.day) + " \u00b7 " + panel.aheadText(cityRow.zone.diff)
                                    color: panel.dim
                                    font.family: Material3.fontFamily
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                }
                            }

                            Column {
                                id: cityClock
                                anchors.right: parent.right
                                // Slides left to make room for the remove button.
                                anchors.rightMargin: cityHover.hovered ? 30 : 0
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 1
                                Behavior on anchors.rightMargin {
                                    NumberAnimation { duration: Material3.durationShort; easing.type: Easing.OutCubic }
                                }

                                Text {
                                    anchors.right: parent.right
                                    text: cityRow.zone && cityRow.zone.ok ? cityRow.zone.time : "\u2013"
                                    color: panel.ink
                                    font.family: Material3.fontFamily
                                    font.pixelSize: 18
                                    font.weight: Font.Medium
                                }
                                // Weather is the current weather, so it steps
                                // aside while another time is being compared.
                                Text {
                                    anchors.right: parent.right
                                    visible: text !== ""
                                    text: !panel.comparing && cityRow.wx
                                        ? Math.round(cityRow.wx.temp) + "\u00b0 " + WorldClock.condition(cityRow.wx.code)
                                        : ""
                                    color: panel.dim
                                    font.family: Material3.fontFamily
                                    font.pixelSize: 11
                                }
                            }

                            Rectangle {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                width: 22
                                height: 22
                                radius: 11
                                visible: opacity > 0
                                opacity: cityHover.hovered ? 1 : 0
                                color: Material3.glassFill(removeHover.hovered ? 0.26 : 0.14)
                                Behavior on opacity { NumberAnimation { duration: Material3.durationShort } }

                                Icon {
                                    anchors.centerIn: parent
                                    name: "close"
                                    size: 13
                                    fill: true
                                    color: panel.ink
                                }
                                HoverHandler { id: removeHover }
                                TapHandler { onTapped: WorldClock.remove(cityRow.index) }
                            }

                            HoverHandler { id: cityHover }
                        }
                    }
                }
            }

            Text {
                visible: WorldClock.cities.length === 0
                width: parent.width
                text: "No cities yet. Add one to see its time here."
                color: panel.dim
                font.family: Material3.fontFamily
                font.pixelSize: 12
                wrapMode: Text.WordWrap
            }

            // ── Add a city ───────────────────────────────────────
            Item {
                visible: !panel.adding
                width: parent.width
                height: 32

                Rectangle {
                    anchors.fill: parent
                    radius: Material3.glassRadius(10)
                    color: Material3.glassWash
                    opacity: addHover.hovered ? 0.1 : 0.05
                }
                Row {
                    anchors.centerIn: parent
                    spacing: 6
                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "add"
                        size: 15
                        color: panel.ink
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Add city"
                        color: panel.ink
                        font.family: Material3.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.Medium
                    }
                }
                HoverHandler { id: addHover }
                TapHandler {
                    onTapped: {
                        panel.adding = true
                        addField.focusInput()
                    }
                }
            }

            Column {
                visible: panel.adding
                width: parent.width
                spacing: 6

                Field {
                    id: addField
                    width: parent.width
                    placeholder: "City or country"
                    rightInset: 32
                    // Enter takes the first match.
                    onAccepted: if (panel.matches.length > 0) panel.choose(panel.matches[0])

                    Item {
                        anchors.right: parent.right
                        anchors.rightMargin: 5
                        anchors.verticalCenter: parent.verticalCenter
                        width: 22
                        height: 22

                        Rectangle {
                            anchors.fill: parent
                            radius: 11
                            color: Material3.glassWash
                            opacity: cancelHover.hovered ? 0.2 : 0
                        }
                        Icon {
                            anchors.centerIn: parent
                            name: "close"
                            size: 13
                            fill: true
                            color: panel.dim
                        }
                        HoverHandler { id: cancelHover }
                        TapHandler { onTapped: panel.stopAdding() }
                    }
                }

                Repeater {
                    model: panel.matches

                    delegate: Item {
                        id: matchRow
                        required property var modelData
                        required property int index

                        width: parent ? parent.width : 0
                        height: 32

                        Rectangle {
                            anchors.fill: parent
                            radius: Material3.glassRadius(8)
                            color: Material3.glassInk
                            // The first match is the one Enter adds.
                            opacity: matchHover.hovered ? 0.14 : (matchRow.index === 0 ? 0.07 : 0)
                        }
                        Text {
                            id: matchName
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: matchRow.modelData.name
                            color: panel.ink
                            font.family: Material3.fontFamily
                            font.pixelSize: 13
                        }
                        Text {
                            anchors.left: matchName.right
                            anchors.leftMargin: 10
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            horizontalAlignment: Text.AlignRight
                            text: matchRow.modelData.country
                            color: panel.dim
                            font.family: Material3.fontFamily
                            font.pixelSize: 11
                            elide: Text.ElideRight
                        }
                        HoverHandler { id: matchHover }
                        TapHandler { onTapped: panel.choose(matchRow.modelData) }
                    }
                }

                Text {
                    visible: addField.text.trim() !== "" && panel.matches.length === 0
                    width: parent.width
                    text: "No match in the built-in city list."
                    color: panel.dim
                    font.family: Material3.fontFamily
                    font.pixelSize: 11
                    wrapMode: Text.WordWrap
                }
            }
        }
    }
}
