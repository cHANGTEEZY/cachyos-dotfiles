import QtQuick
import "../../components"
import "../../themes"

// Toggle switch drawn as a mechanical slide rather than an M3 pill.
//
// The M3 original grew its circular handle from 16px to 24px on check, which
// is a soft, organic gesture — against a hard-edged square track it just read
// as the thumb wobbling. Here the thumb is a fixed square that snaps between
// two detents, with a grip texture and a lit track when live, so the state is
// legible from the silhouette alone rather than from color only.
Item {
    id: root

    property bool checked: false
    signal toggled(bool checked)

    implicitWidth: 48
    implicitHeight: 26

    // Editorial themes: a glass pill with a round knob, neutral colours and
    // no grip lines (those belong to the HUD look).
    readonly property bool editorial: Material3.chromeEdges
    readonly property int _inset: 3
    readonly property int _thumb: root.height - root._inset * 2
    // Motion is short and hard — a switch should feel like it clicks over,
    // and `reduceMotion` removes the travel entirely rather than slowing it.
    readonly property int _dur: Material3.reduceMotion ? 0 : Material3.durationShort

    Rectangle {
        id: track
        anchors.fill: parent
        radius: root.editorial ? height / 2 : Material3.shapeSM
        color: root.editorial
            ? Material3.withAlpha(Material3.on.surface, root.checked ? 0.28 : 0.08)
            : root.checked ? Material3.withAlpha(Material3.primary, 0.18) : Material3.surfaceContainerLowest
        border.width: 1
        border.color: root.editorial
            ? Material3.withAlpha(Material3.on.surface, root.checked ? 0.3 : 0.12)
            : root.checked ? Material3.primary : Material3.outline

        Behavior on color { ColorAnimation { duration: root._dur } }
        Behavior on border.color { ColorAnimation { duration: root._dur } }

        ChromeEdge { radius: track.radius }
    }

    // The thumb's two edges travel separately: the leading one springs to
    // the far detent, the trailing one follows, so it stretches and settles.
    LiquidSpan {
        id: travel
        from: root.checked ? root.width - root._thumb - root._inset : root._inset
        to: from + root._thumb
    }

    Rectangle {
        id: thumb
        width: travel.b - travel.a
        height: root._thumb
        radius: root.editorial ? height / 2 : Material3.shapeXS
        anchors.verticalCenter: parent.verticalCenter
        x: travel.a
        color: root.editorial
            ? (root.checked ? Material3.on.surface : Material3.withAlpha(Material3.on.surface, 0.45))
            : root.checked ? Material3.primary : Material3.outline

        Behavior on color { ColorAnimation { duration: root._dur } }
        ChromeEdge { radius: thumb.radius }

        // Grip: three hairlines across the thumb, the visual shorthand for
        // something meant to be pushed.
        Row {
            visible: !root.editorial
            anchors.centerIn: parent
            spacing: 2

            Repeater {
                model: 3

                Rectangle {
                    width: 1
                    height: Math.max(0, root._thumb - 10)
                    color: root.checked
                        ? Material3.withAlpha(Material3.on.primary, 0.55)
                        : Material3.withAlpha(Material3.surface, 0.55)
                }
            }
        }
    }

    StateLayer {
        anchors.fill: parent
        radius: root.editorial ? height / 2 : Material3.shapeSM
        color: root.checked && !root.editorial ? Material3.primary : Material3.on.surfaceVariant
        onTapped: {
            root.checked = !root.checked
            root.toggled(root.checked)
        }
    }
}
