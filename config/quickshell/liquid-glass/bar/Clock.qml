import QtQuick
import QtQuick.Effects
import Quickshell
import "../themes"

// Bar clock. The colon blinks on the second, which is the one place in the
// shell where the seconds-precision tick is actually visible — the digits
// themselves only redraw once a minute.
Item {
    id: root
    implicitWidth: label.implicitWidth
    implicitHeight: label.implicitHeight

    SystemClock {
        id: clk
        precision: SystemClock.Seconds
    }

    readonly property bool tick: clk.date.getSeconds() % 2 === 0

    Text {
        id: label
        anchors.centerIn: parent
        // Rich text so the separator can dim independently of the digits;
        // a plain Text would blink the whole string.
        textFormat: Text.StyledText
        text: Qt.formatTime(clk.date, "HH")
              + "<font color='" + (Material3.chromeEdges ? Material3.on.surfaceVariant
                                   : root.tick ? Material3.primary : Material3.outlineVariant) + "'>:</font>"
              + Qt.formatTime(clk.date, "mm")
        // Editorial: a calm neutral clock; the HUD look lights it in the accent.
        color: Material3.chromeEdges ? Material3.on.surface : Material3.primary
        font.family: Material3.fontFamilyMono
        font.pixelSize: Material3.titleSize
        font.weight: Material3.chromeEdges ? Font.Medium : Font.Bold
        font.letterSpacing: 1.5

        // A real blurred bloom that follows the glyph outlines. The stacked-
        // rectangle trick in Glow.qml works for rectangular chrome but hugs
        // the text *bounding box* here, which reads as a highlight block
        // rather than lit type — so this one case pays for a blur pass.
        // The clock repaints once a minute (plus the colon blink), so the
        // extra texture round-trip is not on a hot path.
        layer.enabled: Material3.glowEnabled
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Material3.primary
            shadowBlur: 0.55
            shadowOpacity: 0.55
            shadowHorizontalOffset: 0
            shadowVerticalOffset: 0
        }
    }
}
