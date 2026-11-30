import QtQuick
import "../themes"

// Animates a 1-D span (an indicator's left/right or top/bottom edges) so it
// moves like liquid: the edge in the direction of travel springs ahead fast,
// the trailing edge follows on a softer spring, so the span stretches toward
// its target and then pulls itself together. Bind `from`/`to` to the target
// edges and draw from `a`/`b`.
Item {
    id: root
    visible: false

    property real from: 0
    property real to: 0

    // Direction of travel, judged against where the span is now. It holds
    // steady for the whole move, so each edge keeps its role throughout.
    readonly property bool _forward: from + to >= a + b

    property real a: from
    property real b: to

    Behavior on a {
        enabled: !Material3.reduceMotion
        SpringAnimation { spring: root._forward ? 2.3 : 7; damping: root._forward ? 0.28 : 0.55; epsilon: 0.2 }
    }
    Behavior on b {
        enabled: !Material3.reduceMotion
        SpringAnimation { spring: root._forward ? 7 : 2.3; damping: root._forward ? 0.55 : 0.28; epsilon: 0.2 }
    }
}
