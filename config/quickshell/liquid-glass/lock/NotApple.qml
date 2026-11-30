import QtQuick
import QtQuick.Shapes
import QtQuick.Effects

// "Not Apple", hand-drawn monoline script (four pen strokes, in writing
// order), drawn on a 900 x 300 canvas and scaled to the item's width.
//
//   progress  how much has been written, 0..1, at an even pen speed
//   sweep     a prism glint crossing the finished word, 0..1 (-1 = none)
//   lightX    where the resting prism light sits, 0..1 across the word
Item {
    id: root

    property real progress: 1
    property real sweep: -1
    property real lightX: 0.5
    property real weight: 10
    property color ink: "#ededea"

    implicitWidth: 900
    implicitHeight: 300

    readonly property var lengths: [1074.7, 60.4, 375.1, 1966.9]
    readonly property real total: 3477.1
    // Length of each stroke written so far.
    readonly property var written: {
        const out = []
        let left = progress * total
        for (let i = 0; i < lengths.length; i++) {
            out.push(Math.max(0, Math.min(lengths[i], left)))
            left -= lengths[i]
        }
        return out
    }

    // The strokes in plain white; the shader below colours them. A stroke
    // the pen hasn't reached is transparent, since a zero-length dash with
    // round caps would still paint a dot.
    Item {
        id: inkLayer
        anchors.fill: parent
        visible: false
        Shape {
            width: 900
            height: 300
            scale: root.width / 900
            transformOrigin: Item.TopLeft
            ShapePath {
                fillColor: "transparent"
                strokeColor: root.written[0] > 0 ? "white" : "transparent"
                strokeWidth: root.weight
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                strokeStyle: ShapePath.DashLine
                dashPattern: [Math.max(0.001, root.written[0] / root.weight), 1274.7 / root.weight]
                PathSvg { path: "M58 214 C62 170 70 110 92 62 C96 54 102 54 104 64 C116 118 134 176 146 204 C150 212 156 212 158 202 C166 150 172 98 184 58 C186 52 190 50 194 56 C200 70 196 100 204 116 C212 128 236 122 254 118 C232 120 218 140 220 166 C222 196 244 210 264 196 C282 182 284 140 266 122 C278 132 290 132 302 128 C312 122 318 108 326 82 C318 120 312 160 314 190 C316 208 330 212 346 196" }
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: root.written[1] > 0 ? "white" : "transparent"
                strokeWidth: root.weight
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                strokeStyle: ShapePath.DashLine
                dashPattern: [Math.max(0.001, root.written[1] / root.weight), 260.4 / root.weight]
                PathSvg { path: "M294 112 C312 108 332 106 354 108" }
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: root.written[2] > 0 ? "white" : "transparent"
                strokeWidth: root.weight
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                strokeStyle: ShapePath.DashLine
                dashPattern: [Math.max(0.001, root.written[2] / root.weight), 575.1 / root.weight]
                PathSvg { path: "M392 216 C420 170 450 104 482 50 C486 44 492 44 492 52 C494 100 500 160 512 208 C514 214 518 214 520 208" }
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: root.written[3] > 0 ? "white" : "transparent"
                strokeWidth: root.weight
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                strokeStyle: ShapePath.DashLine
                dashPattern: [Math.max(0.001, root.written[3] / root.weight), 2166.9 / root.weight]
                PathSvg { path: "M418 150 C450 140 486 138 520 140 C540 140 552 130 560 118 C558 170 556 230 552 284 C556 222 560 170 566 136 C578 112 612 112 620 140 C628 172 604 206 578 198 C570 196 566 190 566 184 C574 216 612 204 626 160 C632 150 636 136 640 122 C638 170 636 230 632 284 C636 222 640 170 646 136 C658 112 692 112 700 140 C708 172 684 206 658 198 C650 196 646 190 646 184 C654 216 698 200 716 140 C732 104 742 70 736 50 C730 34 714 40 712 64 C708 100 712 160 720 192 C726 210 744 208 758 192 C770 178 790 168 804 160 C820 150 818 128 800 128 C780 128 768 152 770 174 C772 198 792 212 816 204 C834 198 848 184 858 170" }
            }
        }
    }
    ShaderEffectSource {
        id: inkTex
        anchors.fill: parent
        sourceItem: inkLayer
        hideSource: true
        samples: 4
        visible: false
    }

    // Soft blue halo under the ink.
    MultiEffect {
        anchors.fill: parent
        source: inkTex
        blurEnabled: true
        blur: 1.0
        blurMax: 24
        colorization: 1.0
        colorizationColor: "#9db4ff"
        opacity: 0.35
    }

    ShaderEffect {
        anchors.fill: parent
        fragmentShader: Qt.resolvedUrl("inkprism.frag.qsb")
        property variant source: inkTex
        property real lightX: root.lightX
        property real sweep: root.sweep
        property color ink: root.ink
    }

    // The pen tip: a short brighter segment at the end of what's written.
    Shape {
        width: 900
        height: 300
        scale: root.width / 900
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.GeometryRenderer
        opacity: 0.9
            ShapePath {
                readonly property real w: root.written[0]
                fillColor: "transparent"
                strokeColor: root.progress < 1 && w > 0 && w < 1074.7 ? "white" : "transparent"
                strokeWidth: root.weight + 2
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                strokeStyle: ShapePath.DashLine
                dashOffset: -Math.max(0, w - 26) / (root.weight + 2)
                dashPattern: [Math.max(0.001, Math.min(26, w)) / (root.weight + 2), 1474.7 / (root.weight + 2)]
                PathSvg { path: "M58 214 C62 170 70 110 92 62 C96 54 102 54 104 64 C116 118 134 176 146 204 C150 212 156 212 158 202 C166 150 172 98 184 58 C186 52 190 50 194 56 C200 70 196 100 204 116 C212 128 236 122 254 118 C232 120 218 140 220 166 C222 196 244 210 264 196 C282 182 284 140 266 122 C278 132 290 132 302 128 C312 122 318 108 326 82 C318 120 312 160 314 190 C316 208 330 212 346 196" }
            }
            ShapePath {
                readonly property real w: root.written[1]
                fillColor: "transparent"
                strokeColor: root.progress < 1 && w > 0 && w < 60.4 ? "white" : "transparent"
                strokeWidth: root.weight + 2
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                strokeStyle: ShapePath.DashLine
                dashOffset: -Math.max(0, w - 26) / (root.weight + 2)
                dashPattern: [Math.max(0.001, Math.min(26, w)) / (root.weight + 2), 460.4 / (root.weight + 2)]
                PathSvg { path: "M294 112 C312 108 332 106 354 108" }
            }
            ShapePath {
                readonly property real w: root.written[2]
                fillColor: "transparent"
                strokeColor: root.progress < 1 && w > 0 && w < 375.1 ? "white" : "transparent"
                strokeWidth: root.weight + 2
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                strokeStyle: ShapePath.DashLine
                dashOffset: -Math.max(0, w - 26) / (root.weight + 2)
                dashPattern: [Math.max(0.001, Math.min(26, w)) / (root.weight + 2), 775.1 / (root.weight + 2)]
                PathSvg { path: "M392 216 C420 170 450 104 482 50 C486 44 492 44 492 52 C494 100 500 160 512 208 C514 214 518 214 520 208" }
            }
            ShapePath {
                readonly property real w: root.written[3]
                fillColor: "transparent"
                strokeColor: root.progress < 1 && w > 0 && w < 1966.9 ? "white" : "transparent"
                strokeWidth: root.weight + 2
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                strokeStyle: ShapePath.DashLine
                dashOffset: -Math.max(0, w - 26) / (root.weight + 2)
                dashPattern: [Math.max(0.001, Math.min(26, w)) / (root.weight + 2), 2366.9 / (root.weight + 2)]
                PathSvg { path: "M418 150 C450 140 486 138 520 140 C540 140 552 130 560 118 C558 170 556 230 552 284 C556 222 560 170 566 136 C578 112 612 112 620 140 C628 172 604 206 578 198 C570 196 566 190 566 184 C574 216 612 204 626 160 C632 150 636 136 640 122 C638 170 636 230 632 284 C636 222 640 170 646 136 C658 112 692 112 700 140 C708 172 684 206 658 198 C650 196 646 190 646 184 C654 216 698 200 716 140 C732 104 742 70 736 50 C730 34 714 40 712 64 C708 100 712 160 720 192 C726 210 744 208 758 192 C770 178 790 168 804 160 C820 150 818 128 800 128 C780 128 768 152 770 174 C772 198 792 212 816 204 C834 198 848 184 858 170" }
            }
    }
}
