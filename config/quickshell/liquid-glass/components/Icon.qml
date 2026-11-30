import QtQuick
import "../themes"

// Material Symbols Rounded glyph. `name` looks up Material3.icons; `fill`
// drives the variable font's FILL axis (0 = outline, 1 = filled) which M3
// uses to indicate active/selected state (e.g. a filled wifi glyph).
Text {
    id: root

    property string name: "circle"
    property real size: Material3.bodySize + 6
    property bool fill: false

    text: Material3.icon(name)
    color: Material3.on.surface
    font.family: Material3.iconFontFamily
    font.pixelSize: size
    font.weight: fill ? Font.Medium : Font.Normal
    // Chrome-edge themes draw icons as thin strokes to match their light
    // type; Material Symbols is a variable font, so this is just its weight
    // axis. Others keep the regular weight.
    font.variableAxes: Material3.chromeEdges && !fill && !Material3.lucideIcons ? { "wght": 250 } : ({})

    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter

    Behavior on color { ColorAnimation { duration: Material3.durationShort } }
}
