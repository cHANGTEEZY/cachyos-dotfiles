import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import "../components"
import "../services"
import "../themes"

// The bar's right-hand readout panel: network/volume/battery glyphs, and the
// shade's pull handle — tap toggles, vertical drag rubber-bands a 0..1
// progress (clamped, spring-settles back to 0 on release so the shade can
// decide whether to snap open or closed).
//
// Styled as a cut panel: `primary` (amber) carries the live values and the
// panel itself stays neutral. The yellow accent is deliberately absent here —
// it's reserved for the dock's own framing, and a second warm accent this
// close to the readouts just competes with them.
Item {
    id: root

    signal tapToggle()
    signal dragProgress(real progress, bool active)

    // Whether the shade is currently open — lets the drag gesture run
    // symmetrically: closed→drag down opens, open→drag up closes.
    property bool targetOpen: false

    // Volume state comes from AudioService so the glyph tracks the actual
    // output device — a connected headset shows a headphone icon rather than
    // a generic speaker.
    readonly property real volume: AudioService.volume
    readonly property bool muted: AudioService.muted

    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery && battery.isPresent
    readonly property bool charging: hasBattery && battery.state === UPowerDeviceState.Charging
    readonly property real pct: hasBattery ? battery.percentage : 0

    // Graduated "battery android" glyph that visually tracks charge level,
    // rather than a binary full/charging icon.
    readonly property string batteryIcon: charging
        ? "battery_android_bolt"
        : pct >= 0.95 ? "battery_android_full"
        : "battery_android_" + Math.max(0, Math.min(6, Math.floor(pct * 7)))

    // Charge reads green while healthy and warms through yellow to red as it
    // drains — the inverse of the load ramp, since for a battery *full* is
    // the good end. Charging is amber regardless of level.
    readonly property color batteryAccent: charging ? Material3.primary
        : pct <= 0.15 ? Material3.error
        : pct <= 0.30 ? Material3.tertiary
        : Material3.success

    // Was `Material3.shapeLG * 2`, which tracked the corner radius; now that
    // the shape scale is near-zero that would collapse the padding, so the
    // side inset is its own constant.
    implicitWidth: pillRow.implicitWidth + 16
    implicitHeight: 26

    PwObjectTracker { objects: [Pipewire.defaultAudioSink] }

    Surface {
        id: pill
        anchors.fill: parent
        // Editorial (chrome-edge themes): no boxed pill, just the icons in
        // the bar's own cell rhythm; hover still tints and lights the edge.
        readonly property bool editorial: Material3.chromeEdges
        radius: editorial ? Material3.shapeMD : Material3.shapeSM
        restColor: editorial ? "transparent" : Material3.surfaceContainerHigh
        borderColorRest: editorial ? "transparent" : Material3.outlineVariant

        StateLayer {
            id: layer
            color: Material3.primary
            radius: pill.radius
        }

        Row {
            id: pillRow
            anchors.centerIn: parent
            spacing: 16
            leftPadding: 14
            rightPadding: 14

            // Connectivity sits in the cool half of the palette so it reads
            // as a different *kind* of value than the warm load gauges.
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: "wifi"
                size: 20
                color: pill.editorial ? Material3.on.surfaceVariant : Material3.info
            }

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: AudioService.volumeIcon
                size: 20
                color: root.muted ? Material3.outline
                    : pill.editorial ? Material3.on.surfaceVariant : Material3.primary
            }

            Row {
                anchors.verticalCenter: parent.verticalCenter
                height: 20
                spacing: 4
                visible: root.hasBattery

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: root.batteryIcon
                    size: 20
                    color: pill.editorial && !root.charging && root.pct > 0.2
                        ? Material3.on.surfaceVariant : root.batteryAccent
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Math.round(root.pct * 100) + "%"
                    color: pill.editorial && !root.charging && root.pct > 0.2
                        ? Material3.on.surface : root.batteryAccent
                    font.family: Material3.fontFamilyMono
                    font.pixelSize: Material3.labelSize
                    font.weight: Font.Bold
                }
            }

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: "expand_more"
                size: 20
                color: Material3.on.surfaceVariant
                rotation: root._held ? 180 : 0

                Behavior on rotation {
                    SpringAnimation {
                        mass: Material3.springMass
                        spring: Material3.springStiffness
                        damping: Material3.springDamping
                    }
                }
            }
        }
    }

    property bool _held: false

    DragHandler {
        id: drag
        target: null
        // The pill's nested StateLayer owns its own TapHandler and takes a
        // passive grab on press first; without explicit takeover rights this
        // drag handler can never claim the gesture once vertical motion
        // starts, so drags collapsed into plain taps. Let it steal the grab.
        grabPermissions: PointerHandler.CanTakeOverFromAnything
        property real startY: 0
        property real _progress: root.targetOpen ? 1 : 0

        onActiveChanged: {
            if (active) {
                startY = centroid.position.y
                _progress = root.targetOpen ? 1 : 0
                root._held = true
            } else {
                root._held = false
                root.dragProgress(_progress, false)
            }
        }
        onCentroidChanged: {
            if (active) {
                const dy = centroid.position.y - startY
                const base = root.targetOpen ? 1 : 0
                _progress = Math.max(0, Math.min(1, base + dy / 120))
                root.dragProgress(_progress, true)
            }
        }
    }

    TapHandler {
        onTapped: root.tapToggle()
    }
}
