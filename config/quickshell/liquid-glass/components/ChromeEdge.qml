import QtQuick
import "../themes"

// Chrome edge for any rounded control or panel (see chromeedge.frag). It is
// dark at rest. On hover it fades in with the light turned toward the
// pointer and following it, and a press sends a glint once around the rim.
// Only active in themes that ask for it (`effects.chromeEdges`).
//
// It stacks above the control's content (it only draws a thin rim) but
// takes no input itself: its hover and press trackers are attached to the
// control it decorates (its parent). Hover is always delivered to an item's
// parents, so the light follows the pointer anywhere over the control, while
// the control's own children (icons, buttons, state layers) still get their
// hover. Handlers on this item would sit on top of those children and
// swallow it.
Item {
    id: root
    anchors.fill: parent
    z: 1000
    // The pointer-following rim is off on every panel, control, and icon.
    visible: false

    property real radius: 0
    // Exposed so other layers (the dock's droplet light) can share this
    // light: its direction and whether the pointer is over it.
    readonly property bool hovered: _hover ? _hover.hovered : false

    property HoverHandler _hover: null
    property PointHandler _press: null
    Component.onCompleted: {
        if (!root.parent) return
        _hover = Qt.createQmlObject('import QtQuick; HoverHandler { blocking: false }', root.parent, "ChromeEdgeHover")
        _press = Qt.createQmlObject('import QtQuick; PointHandler {}', root.parent, "ChromeEdgePress")
    }
    Connections {
        target: root._hover
        enabled: root.visible
        function onPointChanged() { if (root._hover.hovered) root._aim(root._hover.point.position.x, root._hover.point.position.y) }
        function onHoveredChanged() { if (!root._hover.hovered) root._aimAngle(root._rest) }
    }
    Connections {
        target: root._press
        enabled: root.visible
        function onActiveChanged() {
            if (root._press.active && !Material3.reduceMotion) {
                root._target += 2 * Math.PI
                root.angle = root._target
            }
        }
    }
    // Per-corner radii (top-left, top-right, bottom-right, bottom-left), for
    // shapes like the shade whose corners differ. Defaults to `radius`.
    property vector4d radii: Qt.vector4d(radius, radius, radius, radius)
    // Brightness while idle. 0 for controls; a few things (the launcher's
    // selection, the slider bead) keep a little light on.
    property real restIntensity: 0
    // Brightness on hover: full for small controls, faint for big panels
    // like settings sections, so the pane you're in doesn't glare.
    property real hoverIntensity: 0.8 * Math.max(0.3, Math.min(1, 70 / Math.max(1, Math.min(width, height))))
    // Corner band depth: the mockup's 0.45 for controls, up to 1 for panels.
    property real bandScale: Math.min(1, Math.max(0.45, Math.min(width, height) / 160))

    readonly property real _rest: -Math.PI / 4
    property real _target: _rest
    property real angle: _rest
    Behavior on angle {
        enabled: !Material3.reduceMotion
        SpringAnimation { spring: 3.4; damping: 0.3; epsilon: 0.002 }
    }

    // Aim the light at a point, taking the short way round from where the
    // light is now so it never spins the long way.
    function _aimAngle(a) {
        let d = (a - _target) % (2 * Math.PI)
        if (d > Math.PI) d -= 2 * Math.PI
        if (d < -Math.PI) d += 2 * Math.PI
        _target += d
        angle = _target
    }
    function _aim(x, y) { _aimAngle(Math.atan2(x - width / 2, -(y - height / 2))) }


    ShaderEffect {
        anchors.fill: parent
        anchors.margins: -10
        // Nothing to draw while dark; skip the pass entirely.
        visible: intensity > 0.005
        fragmentShader: Qt.resolvedUrl("chromeedge.frag.qsb")
        property vector2d itemSize: Qt.vector2d(width, height)
        property vector2d rectPos: Qt.vector2d(10, 10)
        property vector2d rectSize: Qt.vector2d(root.width, root.height)
        property vector4d radii: root.radii
        // The 1.5px rim sits just inside the edge, as in the mockup.
        property real edgeOffset: -0.75
        property real bandScale: root.bandScale
        property real angle: root.angle
        property real echo: 0
        property real bloomOut: Material3.darkMode ? 1 : 0
        // Light mode: the same light, gentler, since white on white glares.
        property real intensity: (root.hovered ? root.hoverIntensity : root.restIntensity)
                                 * (Material3.darkMode ? 1 : 0.6)
        Behavior on intensity { NumberAnimation { duration: Material3.durationLong; easing.type: Easing.OutCubic } }
        property vector4d occ0: Qt.vector4d(0, 0, 0, 0)
        property vector4d occ1: Qt.vector4d(0, 0, 0, 0)
        property vector4d occ2: Qt.vector4d(0, 0, 0, 0)
        property vector4d occ3: Qt.vector4d(0, 0, 0, 0)
    }
}
