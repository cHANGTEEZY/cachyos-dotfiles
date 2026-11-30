import QtQuick
import "../../components"
import "../../themes"

// Windows-style "arrange your displays" canvas: one draggable rectangle per
// connected monitor, laid out to scale in Hyprland's logical coordinate space.
//
// The monitor list is passed in (from `hyprctl monitors -j`), so the number of
// rectangles follows whatever is actually plugged in. Dragging edits `layout`
// — an array of { name, x, y, w, h } in logical pixels — which the caller
// reads back to build the `hl.monitor` calls it pushes to Hyprland.
//
// Three behaviours make free dragging feel like Windows rather than a scatter
// plot: edges snap to the other monitors' edges/centres while dragging; a drop
// that overlaps is pushed clear in the direction of travel; and a drop left in
// open space is pulled back flush, so the desktop never has a hole in it.
// Positions are finally normalised so the top-left of the whole desktop sits
// at 0x0, which is what Hyprland expects.
Item {
    id: root

    // Source monitors: { name, width, height, scale, transform, x, y }.
    property var monitors: []

    // Working copy the drag edits. Reassigned wholesale (never mutated in
    // place) so QML's `var` bindings actually see the change.
    property var layout: []

    property int selectedIndex: -1
    property bool dirty: false

    implicitHeight: 240

    // Screen-space mapping, recomputed by fit() rather than bound, so the view
    // doesn't rescale under the cursor mid-drag.
    property real zoom: 0.05
    property real originX: 0
    property real originY: 0

    readonly property int _pad: 16
    readonly property int _snapPx: 12   // snap radius, in on-screen pixels

    // A monitor's on-desktop footprint: physical pixels divided by scale, with
    // the axes swapped for the 90°/270° transforms.
    function _logicalSize(m) {
        const rotated = m.transform === 1 || m.transform === 3
        const w = rotated ? m.height : m.width
        const h = rotated ? m.width : m.height
        const s = m.scale > 0 ? m.scale : 1
        return { w: Math.round(w / s), h: Math.round(h / s) }
    }

    // Rebuild the working layout from the live monitor list, discarding edits.
    function reset() {
        root.layout = root.monitors.map(m => {
            const size = root._logicalSize(m)
            return { name: m.name, x: m.x, y: m.y, w: size.w, h: size.h }
        })
        // Keep whichever monitor was selected — a reset also happens on every
        // refresh after a live change, and yanking the selection back to the
        // first monitor each time would fight the settings above.
        root.selectedIndex = root.layout.length > 0
            ? Math.min(Math.max(root.selectedIndex, 0), root.layout.length - 1)
            : -1
        root.dirty = false
        root.fit()
    }

    // Hyprland names the laptop panel eDP-*/LVDS-*/DSI-*; everything else is
    // an external display that got plugged in.
    function isBuiltIn(name) { return /^(eDP|LVDS|DSI)-/i.test(name) }

    readonly property int builtInIndex:
        root.layout.findIndex(r => root.isBuiltIn(r.name))

    // Default placement for externals: stacked off the built-in panel's
    // top-left, matching what Hyprland's `position = "auto-left"` fallback
    // does at hotplug (externals along the top edge, laptop panel to their
    // right and — because it keeps its own vertical offset — a little lower).
    function autoArrange() {
        if (root.layout.length < 2) return
        const built = root.builtInIndex
        const externals = root.layout.filter((r, i) => i !== built)

        let x = 0
        const placed = {}
        for (const r of externals) { placed[r.name] = { x: x, y: 0 }; x += r.w }
        if (built >= 0) {
            const b = root.layout[built]
            placed[b.name] = { x: x, y: b.y }
        }

        root.layout = root.layout.map(r =>
            ({ name: r.name, x: placed[r.name].x, y: placed[r.name].y, w: r.w, h: r.h }))
        root._normalise()
        root.dirty = true
        root.fit()
    }

    // Scale and centre the whole arrangement inside the canvas.
    function fit() {
        if (root.layout.length === 0) return
        let minX = Infinity, minY = Infinity, maxX = -Infinity, maxY = -Infinity
        for (const r of root.layout) {
            minX = Math.min(minX, r.x);      minY = Math.min(minY, r.y)
            maxX = Math.max(maxX, r.x + r.w); maxY = Math.max(maxY, r.y + r.h)
        }
        const spanW = Math.max(1, maxX - minX)
        const spanH = Math.max(1, maxY - minY)
        // Cap the zoom so a single small display doesn't fill the canvas edge
        // to edge and lose its sense of scale.
        root.zoom = Math.min((root.width - root._pad * 2) / spanW,
                             (root.height - root._pad * 2) / spanH,
                             0.12)
        root.originX = (root.width - spanW * root.zoom) / 2 - minX * root.zoom
        root.originY = (root.height - spanH * root.zoom) / 2 - minY * root.zoom
    }

    onWidthChanged: fit()
    onHeightChanged: fit()
    onMonitorsChanged: reset()

    // Snap the dragged rectangle's candidate position against every other
    // rectangle: aligned edges, centres, and butted-up edges all pull.
    // `tolerance` is in logical pixels; omit it for the on-screen snap radius.
    function _snap(index, x, y, tolerance) {
        const me = root.layout[index]
        const tol = tolerance !== undefined ? tolerance
            : root._snapPx / Math.max(root.zoom, 0.0001)
        let bestX = { d: tol, v: x }
        let bestY = { d: tol, v: y }

        function tryAxis(best, candidate, target) {
            const d = Math.abs(candidate - target)
            if (d < best.d) { best.d = d; best.v = target }
        }

        for (let i = 0; i < root.layout.length; i++) {
            if (i === index) continue
            const o = root.layout[i]
            // Butt against the other monitor's left/right edge, or line up
            // left edges, right edges, or centres.
            tryAxis(bestX, x, o.x + o.w)
            tryAxis(bestX, x, o.x - me.w)
            tryAxis(bestX, x, o.x)
            tryAxis(bestX, x, o.x + o.w - me.w)
            tryAxis(bestX, x, o.x + (o.w - me.w) / 2)

            tryAxis(bestY, y, o.y + o.h)
            tryAxis(bestY, y, o.y - me.h)
            tryAxis(bestY, y, o.y)
            tryAxis(bestY, y, o.y + o.h - me.h)
            tryAxis(bestY, y, o.y + (o.h - me.h) / 2)
        }
        return { x: Math.round(bestX.v), y: Math.round(bestY.v) }
    }

    // Move one monitor to a logical position (already snapped) and republish
    // the array so the delegates re-bind.
    function moveTo(index, x, y) {
        const next = root.layout.map((r, i) =>
            i === index ? { name: r.name, x: x, y: y, w: r.w, h: r.h } : r)
        root.layout = next
        root.dirty = true
    }

    // Overlapping outputs are legal in Hyprland (that's how mirroring-ish
    // setups happen) but they're never what a drag meant, so a dropped monitor
    // gets pushed clear of the ones it landed on.
    //
    // Which way it's pushed follows the *drag*, not the geometry: resolving
    // along the shallowest axis means dragging the laptop panel rightwards
    // across a wide monitor pops it downwards instead, because the vertical
    // intrusion is the shallower one. Snapping past the far edge then becomes
    // unreachable — you can never park one display to the right of another.
    function _resolveOverlap(index, dragDx, dragDy) {
        const horizontal = Math.abs(dragDx) >= Math.abs(dragDy)
        let out = root.layout.slice()
        const me = out[index]

        for (let pass = 0; pass < out.length + 1; pass++) {
            let moved = false
            for (let i = 0; i < out.length; i++) {
                if (i === index) continue
                const o = out[i]
                if (me.x + me.w <= o.x || o.x + o.w <= me.x) continue
                if (me.y + me.h <= o.y || o.y + o.h <= me.y) continue

                // Push out to the far side in the direction of travel. A drag
                // with no movement on the chosen axis falls back to whichever
                // side of the obstacle the monitor's centre already sits on.
                if (horizontal) {
                    const rightwards = dragDx !== 0 ? dragDx > 0
                        : (me.x + me.w / 2) >= (o.x + o.w / 2)
                    me.x = rightwards ? o.x + o.w : o.x - me.w
                } else {
                    const downwards = dragDy !== 0 ? dragDy > 0
                        : (me.y + me.h / 2) >= (o.y + o.h / 2)
                    me.y = downwards ? o.y + o.h : o.y - me.h
                }
                moved = true
            }
            if (!moved) break
        }
        root.layout = out
    }

    // Hyprland wants the desktop's top-left corner at 0x0; shift everything
    // back after a drag that pulled a monitor into negative space.
    function _normalise() {
        let minX = Infinity, minY = Infinity
        for (const r of root.layout) { minX = Math.min(minX, r.x); minY = Math.min(minY, r.y) }
        if (minX === 0 && minY === 0) return
        root.layout = root.layout.map(r =>
            ({ name: r.name, x: r.x - minX, y: r.y - minY, w: r.w, h: r.h }))
    }

    // "<x>x<y>" for one monitor, in the form Hyprland's `position` takes, or
    // null if this canvas doesn't know the monitor.
    function positionFor(name) {
        for (const r of root.layout)
            if (r.name === name) return r.x + "x" + r.y
        return null
    }

    // Does this monitor share an edge with any other? Touching rectangles
    // overlap on one axis and meet exactly on the other.
    function _isAdjacent(index) {
        // Nothing to attach to — a lone monitor is trivially fine where it is.
        if (root.layout.length < 2) return true
        const me = root.layout[index]
        for (let i = 0; i < root.layout.length; i++) {
            if (i === index) continue
            const o = root.layout[i]
            const spanX = me.x < o.x + o.w && o.x < me.x + me.w
            const spanY = me.y < o.y + o.h && o.y < me.y + me.h
            if (spanY && (me.x + me.w === o.x || o.x + o.w === me.x)) return true
            if (spanX && (me.y + me.h === o.y || o.y + o.h === me.y)) return true
        }
        return false
    }

    // Park a stranded monitor flush against whichever neighbour is closest.
    //
    // Snapping each axis to its own nearest edge isn't enough: the two winners
    // can come from different sides of the same neighbour, leaving the monitor
    // touching only at a corner. So the candidates are whole placements — one
    // per (neighbour, side) — where the side fixes one axis and the other is
    // slid along the shared edge, keeping a real overlap rather than a corner.
    function _attachNearest(index) {
        const me = root.layout[index]
        const tol = root._snapPx / Math.max(root.zoom, 0.0001)
        let best = null

        // Slide along the shared edge: stay within the neighbour's span, and
        // prefer a clean alignment (flush start, flush end, centred) if the
        // drop landed near one.
        function slide(want, meSize, oStart, oSize) {
            let v = Math.max(oStart - meSize + Math.min(meSize, oSize) * 0.25,
                             Math.min(want, oStart + oSize - Math.min(meSize, oSize) * 0.25))
            for (const target of [oStart, oStart + oSize - meSize,
                                  oStart + (oSize - meSize) / 2]) {
                if (Math.abs(want - target) <= tol) { v = target; break }
            }
            return Math.round(v)
        }

        for (let i = 0; i < root.layout.length; i++) {
            if (i === index) continue
            const o = root.layout[i]
            const candidates = [
                { x: o.x + o.w,   y: slide(me.y, me.h, o.y, o.h) },  // right of
                { x: o.x - me.w,  y: slide(me.y, me.h, o.y, o.h) },  // left of
                { x: slide(me.x, me.w, o.x, o.w), y: o.y + o.h },    // below
                { x: slide(me.x, me.w, o.x, o.w), y: o.y - me.h },   // above
            ]
            for (const c of candidates) {
                const d = Math.pow(c.x - me.x, 2) + Math.pow(c.y - me.y, 2)
                if (best === null || d < best.d) best = { d: d, x: c.x, y: c.y }
            }
        }
        if (best !== null) root.moveTo(index, best.x, best.y)
    }

    function commitDrag(dragDx, dragDy) {
        const i = root.selectedIndex
        if (i < 0) return
        root._resolveOverlap(i, dragDx || 0, dragDy || 0)

        // A monitor dropped in open space would leave a hole in the desktop,
        // which Windows never allows — pull it back flush against a neighbour.
        if (!root._isAdjacent(i)) {
            root._attachNearest(i)
            root._resolveOverlap(i, dragDx || 0, dragDy || 0)
        }

        root._normalise()
        root.fit()
    }

    Surface {
        anchors.fill: parent
        radius: Material3.shapeSM
        restColor: Material3.surfaceContainerLow
        borderColorRest: Material3.outlineVariant
    }

    Text {
        anchors.centerIn: parent
        visible: root.layout.length === 0
        text: "No monitors detected"
        color: Material3.on.surfaceVariant
        font.family: Material3.fontFamily
        font.pixelSize: Material3.bodySize
    }

    // The model is the monitor *count*, not the layout array. Handing a
    // Repeater a JS array makes it tear down and rebuild every delegate each
    // time the array is reassigned — which, since a drag reassigns the layout
    // on every mouse move, destroyed the MouseArea holding the mouse grab and
    // stalled the drag after a single step. An int model keeps the delegates
    // alive; each one reads its own rect out of `layout` through a binding.
    Repeater {
        model: root.layout.length

        delegate: Item {
            id: tile
            required property int index

            readonly property var rect: root.layout[tile.index] || null
            readonly property bool selected: root.selectedIndex === tile.index

            visible: rect !== null
            x: rect ? root.originX + rect.x * root.zoom : 0
            y: rect ? root.originY + rect.y * root.zoom : 0
            width: rect ? Math.max(24, rect.w * root.zoom) : 0
            height: rect ? Math.max(18, rect.h * root.zoom) : 0

            Behavior on x { enabled: !dragArea.pressed; NumberAnimation { duration: Material3.durationShort } }
            Behavior on y { enabled: !dragArea.pressed; NumberAnimation { duration: Material3.durationShort } }

            Surface {
                anchors.fill: parent
                radius: Material3.shapeXS
                restColor: tile.selected ? Material3.primaryContainer
                                         : Material3.surfaceContainerHigh
                borderColorRest: tile.selected ? Material3.primary : Material3.outline
            }

            Column {
                anchors.centerIn: parent
                spacing: 2

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: tile.rect.name
                    color: tile.selected ? Material3.on.primaryContainer : Material3.on.surface
                    font.family: Material3.fontFamilyMono
                    font.pixelSize: Material3.labelSize
                    font.weight: Font.Bold
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: tile.height > 46
                    text: tile.rect.w + "×" + tile.rect.h
                    color: Material3.on.surfaceVariant
                    font.family: Material3.fontFamilyMono
                    font.pixelSize: Material3.labelSize
                }
            }

            // Manual drag maths rather than `drag.target`: the position has to
            // round-trip through logical coordinates so snapping applies to
            // the real geometry, not to on-screen pixels.
            //
            // The cursor is tracked in *canvas* coordinates, not the tile's
            // own. Tile-local coordinates move with the tile, so once the tile
            // has caught up with the pointer the local offset is back to where
            // it was grabbed — the delta collapses to zero and the drag stalls
            // after a single event.
            MouseArea {
                id: dragArea
                anchors.fill: parent
                cursorShape: Qt.SizeAllCursor
                // The section is a Flickable, which otherwise steals the drag
                // gesture and scrolls the whole page instead of moving the
                // monitor. Holding the grab keeps the drag here.
                preventStealing: true
                property real grabX: 0
                property real grabY: 0
                property real startX: 0
                property real startY: 0
                // Total travel of the drag, kept so the drop knows which way
                // to push the monitor clear of anything it landed on.
                property real dragDx: 0
                property real dragDy: 0

                onPressed: (mouse) => {
                    root.selectedIndex = tile.index
                    const p = dragArea.mapToItem(root, mouse.x, mouse.y)
                    grabX = p.x; grabY = p.y
                    startX = tile.rect.x; startY = tile.rect.y
                    dragDx = 0; dragDy = 0
                }
                onPositionChanged: (mouse) => {
                    if (!dragArea.pressed) return
                    const p = dragArea.mapToItem(root, mouse.x, mouse.y)
                    dragDx = (p.x - grabX) / root.zoom
                    dragDy = (p.y - grabY) / root.zoom
                    const snapped = root._snap(tile.index, startX + dragDx, startY + dragDy)
                    root.moveTo(tile.index, snapped.x, snapped.y)
                }
                onReleased: root.commitDrag(dragDx, dragDy)
            }
        }
    }
}
