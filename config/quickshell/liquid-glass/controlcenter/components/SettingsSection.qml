import QtQuick
import "../../components"
import "../../themes"

// Grouping container for a run of settings rows.
//
// Styled as a cut HUD panel rather than an M3 card: a hard-edged surface with
// a hairline outline, corner ticks at the top corners, and a bracketed title
// that sits *on* the top edge like a labelled instrument bezel. Children are
// declared directly (typically SettingsRow instances) and stack in a Column.
Surface {
    id: root

    default property alias contentData: column.data
    property string title: ""

    width: parent ? parent.width : 0
    implicitHeight: column.implicitHeight + 30
        + (root.title !== "" ? titleText.implicitHeight + 10 : 0)
    // Editorial themes: the same visible glass card as the Control Center
    // home (fill, hairline, faint chrome edge), without the HUD brackets.
    readonly property bool editorial: Material3.chromeEdges
    radius: editorial ? 20 : Material3.shapeSM
    restColor: editorial ? Material3.withAlpha(Material3.on.surface, Material3.darkMode ? 0.055 : 0.04)
                         : Material3.surfaceContainerHigh
    borderColorRest: editorial ? Material3.withAlpha(Material3.on.surface, 0.08) : Material3.outlineVariant
    edgeRest: editorial ? 0.3 : 0

    // Corner ticks — two short accent rules meeting at each top corner. Only
    // the top pair is drawn: bracketing all four turns a tall settings panel
    // into a boxed-in frame, which fights the scrolling column.
    Repeater {
        model: root.editorial ? 0 : 2

        Item {
            required property int index
            readonly property bool leftSide: index === 0

            width: 12
            height: 12
            anchors.top: parent.top
            anchors.left: leftSide ? parent.left : undefined
            anchors.right: leftSide ? undefined : parent.right

            // x-only mirror; `scale: -1` would negate both axes and flip the
            // tick to the bottom edge (see Bar.qml for the same trap).
            transform: Scale {
                xScale: leftSide ? 1 : -1
                origin.x: width / 2
            }

            Rectangle {
                width: parent.width
                height: 1
                anchors.top: parent.top
                color: Material3.withAlpha(Material3.primary, 0.55)
            }
            Rectangle {
                width: 1
                height: parent.height
                anchors.left: parent.left
                color: Material3.withAlpha(Material3.primary, 0.55)
            }
        }
    }

    Column {
        id: outer
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 18
        spacing: 10

        Text {
            id: titleText
            visible: root.title !== ""
            text: root.editorial ? root.title : root.title.toUpperCase()
            color: root.editorial ? Material3.on.surface : Material3.on.surfaceVariant
            font.family: root.editorial ? Material3.fontFamily : Material3.fontFamilyMono
            font.pixelSize: root.editorial ? Material3.bodySize + 2 : Material3.labelSize
            font.weight: root.editorial ? Font.Normal : Font.Bold
            font.letterSpacing: root.editorial ? 0 : 1.4
        }

        Column {
            id: column
            width: outer.width
            spacing: 16
        }
    }
}
