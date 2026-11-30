import QtQuick
import Quickshell
import Quickshell.Services.UPower
import Qt5Compat.GraphicalEffects
import "../components"
import "../themes"

// One screen of the lock, layout A ("Signature"): the wallpaper blurred
// behind glass, "Not Apple" writing itself in the middle, date and time
// small at the top, and the password field as the dock capsule, where the
// dock sits.
Item {
    id: surf

    required property var lockRoot     // Lock.qml: password, errorText, busy, submit()
    property string screenName: ""

    readonly property color ink: "#ededea"
    readonly property color dim: "#9a9a94"

    Backdrop {
        id: backdrop
        anchors.fill: parent
        screenName: surf.screenName
    }
    // The backdrop as a texture, for the password capsule's refraction.
    ShaderEffectSource {
        id: backdropTex
        visible: false
        sourceItem: backdrop
        live: true
        hideSource: false
    }

    // ── Keyboard ─────────────────────────────────────────────────────
    // Plain key handling rather than a hidden text field: every screen
    // shares one password buffer (lockRoot.password).
    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Component.onCompleted: forceActiveFocus()
        Keys.onPressed: e => {
            const r = surf.lockRoot
            if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) r.submit()
            else if (e.key === Qt.Key_Escape) r.password = ""
            else if (e.key === Qt.Key_Backspace)
                r.password = (e.modifiers & Qt.ControlModifier) ? "" : r.password.slice(0, -1)
            else if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_U) r.password = ""
            else if (e.text.length > 0 && !(e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
                     && e.text.charCodeAt(0) >= 32) {
                if (!r.busy) { r.password += e.text; r.errorText = "" }
            } else return
            e.accepted = true
        }
    }

    // ── Pointer light on the lettering ───────────────────────────────
    HoverHandler { id: hover }
    property real lightTarget: hover.hovered
        ? Math.max(-0.3, Math.min(1.3, (hover.point.position.x - word.x) / word.width)) : 0.5

    // ── Date and time ────────────────────────────────────────────────
    SystemClock { id: clock; precision: SystemClock.Minutes }
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(surf.height * 0.09)
        text: {
            let t = Qt.formatDateTime(clock.date, "dddd d MMMM") + "  ·  " + Qt.formatDateTime(clock.date, "HH:mm")
            const b = UPower.displayDevice
            if (b && b.isLaptopBattery) t += "  ·  " + Math.round(b.percentage * 100) + "%"
            return t
        }
        color: surf.ink
        font.family: Material3.fontFamily
        font.pixelSize: 16
        font.weight: Font.Light
    }

    // ── "Not Apple" ──────────────────────────────────────────────────
    NotApple {
        id: word
        width: Math.min(860, surf.width * 0.52)
        height: width / 3
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(surf.height * 0.44 - height / 2)
        progress: 0
        lightX: surf.lightTarget
        Behavior on lightX { SpringAnimation { spring: 3; damping: 0.5; epsilon: 0.002 } }
    }
    SequentialAnimation {
        running: true
        PauseAnimation { duration: 350 }
        NumberAnimation { target: word; property: "progress"; from: 0; to: 1; duration: 2600; easing.type: Easing.InOutCubic }
        PauseAnimation { duration: 250 }
        NumberAnimation { target: word; property: "sweep"; from: 0; to: 1; duration: 1300; easing.type: Easing.InOutCubic }
        ScriptAction { script: word.sweep = -1 }
    }

    // ── Error line ───────────────────────────────────────────────────
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: cap.top
        anchors.bottomMargin: 14
        text: surf.lockRoot.errorText
        color: "#e8a49c"
        font.family: Material3.fontFamily
        font.pixelSize: 13
        opacity: text !== "" ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 200 } }
    }

    // ── Password capsule ─────────────────────────────────────────────
    Item {
        id: cap
        readonly property int count: surf.lockRoot.password.length
        width: Math.max(260, Math.min(420, 120 + Math.min(count, 24) * 13))
        height: 48
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 14
        Behavior on width { SpringAnimation { spring: 4; damping: 0.4; epsilon: 0.3 } }

        property real shake: 0
        transform: Translate { x: cap.shake }
        SequentialAnimation {
            id: shakeAnim
            NumberAnimation { target: cap; property: "shake"; to: -14; duration: 50 }
            NumberAnimation { target: cap; property: "shake"; to: 12; duration: 70 }
            NumberAnimation { target: cap; property: "shake"; to: -8; duration: 70 }
            NumberAnimation { target: cap; property: "shake"; to: 5; duration: 70 }
            NumberAnimation { target: cap; property: "shake"; to: 0; duration: 80 }
        }
        Connections {
            target: surf.lockRoot
            function onFailed() { shakeAnim.restart() }
        }

        RectangularGlow {
            x: parent.width * 0.08
            y: parent.height * 0.45
            width: parent.width * 0.84
            height: parent.height * 0.5
            cornerRadius: height / 2
            glowRadius: 12
            spread: 0
            color: Qt.rgba(0, 0, 0, 0.45)
        }

        Rectangle {
            id: glass
            anchors.fill: parent
            radius: height / 2
            color: Qt.rgba(0.11, 0.11, 0.13, 0.55)
            // Bends the blurred wallpaper behind it, like the dock.
            Refraction {
                target: glass
                screen: ({ name: surf.screenName, width: surf.width, height: surf.height })
                source: backdropTex
                radius: glass.radius
                follow: cap.shake
            }

            ShaderEffect {
                anchors.fill: parent
                fragmentShader: Qt.resolvedUrl("../dock/droplet.frag.qsb")
                property vector2d itemSize: Qt.vector2d(width, height)
                property real radius: glass.radius
                property real angle: edge.angle
                property real strength: 0.8
            }
            ChromeEdge {
                id: edge
                radius: glass.radius
                restIntensity: 0.4
                hoverIntensity: 0.7
                bandScale: 0.6
            }
        }

        Icon {
            anchors.left: parent.left
            anchors.leftMargin: 18
            anchors.verticalCenter: parent.verticalCenter
            name: "lock"
            size: 16
            color: surf.dim
        }

        Text {
            anchors.centerIn: parent
            visible: cap.count === 0
            text: "Enter password"
            color: surf.dim
            font.family: Material3.fontFamily
            font.pixelSize: 14
        }

        Row {
            id: dots
            anchors.centerIn: parent
            spacing: 6
            opacity: surf.lockRoot.busy ? pulse.value : 1
            Repeater {
                model: Math.min(cap.count, 24)
                Rectangle {
                    width: 7
                    height: 7
                    radius: 3.5
                    color: surf.ink
                    scale: 0
                    Component.onCompleted: scale = 1
                    Behavior on scale { SpringAnimation { spring: 6; damping: 0.35; epsilon: 0.01 } }
                }
            }
        }
        QtObject {
            id: pulse
            property real value: 1
            property SequentialAnimation anim: SequentialAnimation {
                running: surf.lockRoot.busy
                loops: Animation.Infinite
                NumberAnimation { target: pulse; property: "value"; to: 0.3; duration: 450; easing.type: Easing.InOutSine }
                NumberAnimation { target: pulse; property: "value"; to: 1; duration: 450; easing.type: Easing.InOutSine }
                onStopped: pulse.value = 1
            }
        }

        Text {
            anchors.right: parent.right
            anchors.rightMargin: 20
            anchors.verticalCenter: parent.verticalCenter
            text: "↵"
            color: surf.dim
            font.family: Material3.fontFamily
            font.pixelSize: 15
            opacity: cap.count > 0 && !surf.lockRoot.busy ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 150 } }
        }
    }
}
