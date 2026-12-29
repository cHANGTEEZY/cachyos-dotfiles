import QtQuick
import "../../components"
import "../../themes"

// Label + value readout above an MSlider — the JSX `Slider` shape:
// a settings row whose trailing control is a full-width slider with
// a textual value (e.g. "Corner roundness — 100%").
Column {
    id: root

    property string label: ""
    property string valueText: ""
    property real value: 0.5
    property real maxValue: 1.0
    property color fillColor: Material3.primary

    signal moved(real value)
    signal committed(real value)

    readonly property bool dragging: slider.dragging
    readonly property real shownValue: slider.shownValue

    spacing: 6

    Row {
        width: parent.width

        Text {
            width: parent.width - valueLabel.implicitWidth
            text: root.label
            color: Material3.on.surface
            font.family: Material3.fontFamily
            font.pixelSize: Material3.bodySize
        }
        Text {
            id: valueLabel
            text: root.valueText
            color: Material3.on.surfaceVariant
            font.family: Material3.fontFamilyMono
            font.pixelSize: Material3.labelSize
            horizontalAlignment: Text.AlignRight
        }
    }

    MSlider {
        id: slider
        width: parent.width
        value: root.value
        maxValue: root.maxValue
        fillColor: root.fillColor
        showReadout: false
        onMoved: (v) => { root.value = v; root.moved(v) }
        onCommitted: (v) => root.committed(v)
    }
}
