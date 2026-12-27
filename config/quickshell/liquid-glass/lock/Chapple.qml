import QtQuick
import QtQuick.Shapes
import QtQuick.Effects

// "Chapple", hand-drawn monoline script (four pen strokes, in writing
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

    readonly property var lengths: [402.8, 548.8, 516.8, 1816.1]
    readonly property real total: 3284.5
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
                dashPattern: [Math.max(0.001, root.written[0] / root.weight), 602.8 / root.weight]
                PathSvg { path: "M253 95 C290 18 174 30 139 131 C108 225 201 234 255 164" }
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: root.written[1] > 0 ? "white" : "transparent"
                strokeWidth: root.weight
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                strokeStyle: ShapePath.DashLine
                dashPattern: [Math.max(0.001, root.written[1] / root.weight), 2548.8 / root.weight]
                PathSvg { path: "M255 164 C280 134 324 42 296 43 C263 44 262 155 254 205 C267 155 292 113 320 125 C348 137 292 247 363 177" }
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: root.written[2] > 0 ? "white" : "transparent"
                strokeWidth: root.weight
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                strokeStyle: ShapePath.DashLine
                dashPattern: [Math.max(0.001, root.written[2] / root.weight), 716.8 / root.weight]
                PathSvg { path: "M363 177 C382 106 443 115 431 147 C410 95 345 166 367 198 C386 225 422 166 434 125 C425 179 414 252 480 118" }
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: root.written[3] > 0 ? "white" : "transparent"
                strokeWidth: root.weight
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                strokeStyle: ShapePath.DashLine
                dashPattern: [Math.max(0.001, root.written[3] / root.weight), 2016.1 / root.weight]
                PathSvg { path: "M480 118 C478 170 476 230 472 284 C476 222 480 170 486 136 C498 112 532 112 540 140 C548 172 524 206 498 198 C490 196 486 190 486 184 C494 216 532 204 546 160 C552 150 556 136 560 122 C558 170 556 230 552 284 C556 222 560 170 566 136 C578 112 612 112 620 140 C628 172 604 206 578 198 C570 196 566 190 566 184 C574 216 618 200 636 140 C652 104 662 70 656 50 C650 34 634 40 632 64 C628 100 632 160 640 192 C646 210 664 208 678 192 C690 178 710 168 724 160 C740 150 738 128 720 128 C700 128 688 152 690 174 C692 198 712 212 736 204 C754 198 768 184 778 170" }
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
                strokeColor: root.progress < 1 && w > 0 && w < 402.8 ? "white" : "transparent"
                strokeWidth: root.weight + 2
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                strokeStyle: ShapePath.DashLine
                dashOffset: -Math.max(0, w - 26) / (root.weight + 2)
                dashPattern: [Math.max(0.001, Math.min(26, w)) / (root.weight + 2), 802.8 / (root.weight + 2)]
                PathSvg { path: "M253 95 C290 18 174 30 139 131 C108 225 201 234 255 164" }
            }
            ShapePath {
                readonly property real w: root.written[1]
                fillColor: "transparent"
                strokeColor: root.progress < 1 && w > 0 && w < 548.8 ? "white" : "transparent"
                strokeWidth: root.weight + 2
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                strokeStyle: ShapePath.DashLine
                dashOffset: -Math.max(0, w - 26) / (root.weight + 2)
                dashPattern: [Math.max(0.001, Math.min(26, w)) / (root.weight + 2), 4548.8 / (root.weight + 2)]
                PathSvg { path: "M255 164 C280 134 324 42 296 43 C263 44 262 155 254 205 C267 155 292 113 320 125 C348 137 292 247 363 177" }
            }
            ShapePath {
                readonly property real w: root.written[2]
                fillColor: "transparent"
                strokeColor: root.progress < 1 && w > 0 && w < 516.8 ? "white" : "transparent"
                strokeWidth: root.weight + 2
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                strokeStyle: ShapePath.DashLine
                dashOffset: -Math.max(0, w - 26) / (root.weight + 2)
                dashPattern: [Math.max(0.001, Math.min(26, w)) / (root.weight + 2), 916.8 / (root.weight + 2)]
                PathSvg { path: "M363 177 C382 106 443 115 431 147 C410 95 345 166 367 198 C386 225 422 166 434 125 C425 179 414 252 480 118" }
            }
            ShapePath {
                readonly property real w: root.written[3]
                fillColor: "transparent"
                strokeColor: root.progress < 1 && w > 0 && w < 1816.1 ? "white" : "transparent"
                strokeWidth: root.weight + 2
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                strokeStyle: ShapePath.DashLine
                dashOffset: -Math.max(0, w - 26) / (root.weight + 2)
                dashPattern: [Math.max(0.001, Math.min(26, w)) / (root.weight + 2), 2216.1 / (root.weight + 2)]
                PathSvg { path: "M480 118 C478 170 476 230 472 284 C476 222 480 170 486 136 C498 112 532 112 540 140 C548 172 524 206 498 198 C490 196 486 190 486 184 C494 216 532 204 546 160 C552 150 556 136 560 122 C558 170 556 230 552 284 C556 222 560 170 566 136 C578 112 612 112 620 140 C628 172 604 206 578 198 C570 196 566 190 566 184 C574 216 618 200 636 140 C652 104 662 70 656 50 C650 34 634 40 632 64 C628 100 632 160 640 192 C646 210 664 208 678 192 C690 178 710 168 724 160 C740 150 738 128 720 128 C700 128 688 152 690 174 C692 198 712 212 736 204 C754 198 768 184 778 170" }
            }
    }
}
