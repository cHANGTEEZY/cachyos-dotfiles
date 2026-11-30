import QtQuick
import "../themes"

// Fake neon bloom: a few nested rectangles, each slightly larger and more
// transparent than the last, stacked behind whatever this is anchored to.
//
// Deliberately not a MultiEffect/GaussianBlur pass — those force the source
// into an FBO and re-render it every frame, and the bar already repaints on
// every clock tick. The short 4-step falloff also *reads* better here: it
// gives the hard-edged halo of a lit sign rather than a soft photographic
// glow, which is the look we're after.
//
// Anchor it to the element it lights and declare it BEFORE that element in
// the same parent so it stacks underneath:
//
//     Glow { anchors.fill: dot; color: Material3.primary; radius: dot.radius }
//     Rectangle { id: dot; ... }
Item {
    id: root

    // Hue of the light. Usually the same color as the element on top.
    property color color: Material3.primary
    // How far past the element's bounds the halo reaches, in px.
    property int spread: Material3.glowSpread
    // Peak alpha of the innermost ring. 0 disables the glow entirely.
    property real strength: Material3.glowStrength
    // Corner radius of the element being lit, so the halo follows its shape.
    property int cornerRadius: 0
    // More steps = smoother falloff, at one more rectangle each.
    property int steps: 4

    visible: Material3.glowEnabled && root.strength > 0

    Repeater {
        model: root.steps

        Rectangle {
            required property int index

            // 0..1 across the falloff — inner rings are small and bright,
            // outer rings are large and nearly invisible.
            readonly property real t: (index + 1) / root.steps

            anchors.centerIn: parent
            width: root.width + root.spread * 2 * t
            height: root.height + root.spread * 2 * t
            radius: root.cornerRadius + root.spread * t

            // Stacked translucent fills accumulate toward the centre, so the
            // per-ring alpha stays low; the +1/steps keeps the outermost ring
            // from landing on exactly zero and rendering for nothing.
            color: Material3.withAlpha(
                root.color,
                root.strength * (1 - t + 1 / root.steps))
        }
    }
}
