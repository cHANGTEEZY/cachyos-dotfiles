import QtQuick
import "../components"
import "../services"
import "../themes"

// Live CPU load for the bar: a segmented gauge plus the current percentage.
//
// This replaced a sparkline of the last N samples. At the load a desktop
// actually idles at, every column in that history rounded to one pixel, so it
// rendered as a row of dim dots — all the ink of a chart with none of the
// information. A segment meter has a floor: even at 2% the first cell is lit
// and the empty cells still draw, so the widget keeps its shape and the eye
// reads position rather than height.
Item {
    id: root

    readonly property int percent: SystemStats.cpuPercent
    readonly property real fraction: Math.max(0, Math.min(1, root.percent / 100))

    // Graded by the shared ramp, so CPU, memory and battery all agree on
    // what "healthy" versus "hot" looks like.
    readonly property color accent: Material3.loadColor(root.fraction)

    property int segments: 8

    implicitWidth: editorial ? 64 : row.implicitWidth
    implicitHeight: 20

    // Editorial: a caption and a number, coloured only when the load is
    // high. The HUD look keeps its icon and segmented gauge.
    readonly property bool editorial: Material3.chromeEdges

    Row {
        visible: root.editorial
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "CPU"
            color: Material3.on.surfaceVariant
            font.family: Material3.fontFamilyMono
            font.pixelSize: Material3.labelSize - 1
            font.letterSpacing: 1.4
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.percent + "%"
            color: root.fraction >= 0.85 ? Material3.error : Material3.on.surface
            font.family: Material3.fontFamilyMono
            font.pixelSize: Material3.labelSize
            Behavior on color { ColorAnimation { duration: Material3.durationMedium } }
        }
    }

    Row {
        id: row
        visible: !root.editorial
        anchors.verticalCenter: parent.verticalCenter
        spacing: 7

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: "speed"
            size: 15
            color: root.accent

            Behavior on color { ColorAnimation { duration: Material3.durationMedium } }
        }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            Repeater {
                model: root.segments

                Rectangle {
                    required property int index

                    // Round up so any non-zero load lights at least one cell —
                    // a gauge that reads empty while the CPU is working is
                    // worse than one that overstates a little.
                    readonly property bool lit:
                        index < Math.ceil(root.fraction * root.segments)

                    width: 3
                    height: 11
                    radius: 0
                    color: lit ? root.accent : Material3.outlineVariant

                    Behavior on color { ColorAnimation { duration: Material3.durationShort } }
                }
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            // Fixed width so neighbouring modules don't shuffle sideways
            // every time the reading crosses 10% or 100%.
            width: 30
            horizontalAlignment: Text.AlignRight
            text: root.percent + "%"
            color: root.accent
            font.family: Material3.fontFamilyMono
            font.pixelSize: Material3.labelSize
            font.weight: Font.Bold

            Behavior on color { ColorAnimation { duration: Material3.durationMedium } }
        }
    }
}
