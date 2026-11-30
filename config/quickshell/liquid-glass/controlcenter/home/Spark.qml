import QtQuick
import "../../themes"

// A small line chart of a series, scaled to its own maximum (or `max`).
Canvas {
    id: root
    property var points: []
    property real max: 100
    property color stroke: Material3.on.surfaceVariant
    onPointsChanged: requestPaint()
    onStrokeChanged: requestPaint()
    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        if (points.length < 2) return
        const m = Math.max(max, ...points)
        ctx.strokeStyle = stroke
        ctx.lineWidth = 1.3
        ctx.beginPath()
        for (let i = 0; i < points.length; i++) {
            const x = i / Math.max(1, points.length - 1) * width
            const y = height - (points[i] / m) * (height - 2) - 1
            if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y)
        }
        ctx.stroke()
    }
}
