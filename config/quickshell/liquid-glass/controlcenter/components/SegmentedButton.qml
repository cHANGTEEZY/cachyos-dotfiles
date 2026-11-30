import QtQuick
import "../../components"
import "../../themes"

// M3 segmented button group — single-select row of options sharing one
// tonal track, with the active segment highlighted via a sliding indicator.
//
// The width is measured from the option labels rather than inherited from a
// parent. SettingsRow sizes its trailing control slot from `childrenRect`, so
// a control with no `implicitWidth` collapses to zero and renders nothing at
// all — which is exactly what this component used to do everywhere it was
// used. Segments are kept uniform so the indicator can be positioned
// arithmetically, and because ragged segment widths read as misalignment.
Item {
    id: root

    property var options: []        // list<string>
    property int currentIndex: 0
    signal selected(int index)

    // Measures label widths without instantiating throwaway Text items.
    FontMetrics {
        id: metrics
        font.family: Material3.fontFamily
        font.pixelSize: Material3.labelSize
    }

    readonly property real segmentWidth: {
        let w = 64                              // floor, so "On"/"Off" aren't cramped
        for (let i = 0; i < root.options.length; i++) {
            // The selected segment renders at Medium weight, a little wider
            // than measured here; the padding covers the difference.
            w = Math.max(w, metrics.advanceWidth(root.options[i]) + 32)
        }
        return Math.ceil(w)
    }

    implicitWidth: root.segmentWidth * Math.max(1, root.options.length)
    implicitHeight: 40

    Surface {
        id: track
        anchors.fill: parent
        // Editorial themes: a glass track; the active option is brighter
        // glass rather than an accent tint with a lit edge.
        readonly property bool editorial: Material3.chromeEdges
        radius: editorial ? height / 2 : Material3.shapeSM
        restColor: editorial ? Material3.withAlpha(Material3.on.surface, 0.05) : Material3.surfaceContainerHighest
        border.width: 1
        border.color: editorial ? Material3.withAlpha(Material3.on.surface, 0.08) : Material3.outlineVariant

        Rectangle {
            id: indicator
            x: root.segmentWidth * root.currentIndex
            width: root.segmentWidth
            height: parent.height
            radius: track.editorial ? height / 2 : Material3.shapeSM
            color: track.editorial ? Material3.withAlpha(Material3.on.surface, 0.16)
                                   : Material3.withAlpha(Material3.primary, 0.18)

            // Lit leading edge on the active segment, matching the treatment
            // used for active rows elsewhere in the shell.
            Rectangle {
                visible: !track.editorial
                width: 2
                height: parent.height
                anchors.left: parent.left
                color: Material3.primary
            }

            Behavior on x {
                SpringAnimation {
                    mass: Material3.springMass
                    spring: Material3.springStiffness
                    damping: Material3.springDamping
                }
            }
        }

        Row {
            anchors.fill: parent

            Repeater {
                model: root.options

                delegate: Item {
                    id: segment
                    required property string modelData
                    required property int index

                    width: root.segmentWidth
                    height: track.height

                    StateLayer {
                        anchors.fill: parent
                        radius: track.editorial ? height / 2 : Material3.shapeSM
                        color: track.editorial ? Material3.on.surface : Material3.primary
                        onTapped: {
                            root.currentIndex = segment.index
                            root.selected(segment.index)
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: segment.modelData
                        color: root.currentIndex === segment.index
                            ? (track.editorial ? Material3.on.surface : Material3.primary)
                            : Material3.on.surfaceVariant
                        font.family: Material3.fontFamily
                        font.pixelSize: Material3.labelSize
                        font.weight: root.currentIndex === segment.index
                            ? Font.DemiBold : Font.Normal

                        Behavior on color { ColorAnimation { duration: Material3.durationShort } }
                    }
                }
            }
        }
    }
}
