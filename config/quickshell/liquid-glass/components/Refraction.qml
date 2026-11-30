import QtQuick
import Quickshell.Wayland
import "../services"

// Real refraction for a glass shape. Place inside the shape (it fills its
// parent) and say what is behind it:
//
//   source: "wallpaper"  the screen's wallpaper, as awww draws it. For the
//                        dock, whose strip of screen no window ever covers.
//   source: "screen"     a live capture of the screen, running only while
//                        this is visible. Rim-only, since the capture holds
//                        this shape's own last frame.
//   source: <Item>       a texture that covers the whole screen (e.g. the
//                        lock screen's backdrop).
//
// `windowX/windowY`: where the shape's window sits on the screen.
Item {
    id: root

    required property Item target
    required property var screen
    property var source: "wallpaper"
    property real radius: 24
    property real strength: 1
    property real windowX: 0
    property real windowY: 0
    // Bind to anything that moves the shape without changing its own x/y
    // (an animated parent), so the refraction follows it.
    property var follow: null

    anchors.fill: parent

    readonly property bool live: source === "screen"
    readonly property bool wanted: strength > 0.01 && target.visible && target.opacity > 0.01
    readonly property size screenSize: Qt.size(screen ? screen.width : 1920, screen ? screen.height : 1080)
    readonly property var texture: live ? captureTex : source === "wallpaper" ? wall : source
    visible: wanted && (live ? capture.hasContent
                       : source === "wallpaper" ? wall.status === Image.Ready : !!source)

    Image {
        id: wall
        visible: false
        width: root.screenSize.width
        height: root.screenSize.height
        source: {
            if (root.source !== "wallpaper") return ""
            const p = Wallpaper.pathFor(root.screen ? root.screen.name : "")
            return p ? "file://" + p : ""
        }
        sourceSize: Qt.size(width, height)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
    }

    ScreencopyView {
        id: capture
        visible: false
        width: root.screenSize.width
        height: root.screenSize.height
        captureSource: root.live && root.wanted ? root.screen : null
        live: root.live && root.wanted
    }
    ShaderEffectSource {
        id: captureTex
        visible: false
        sourceItem: capture
        live: true
        hideSource: true
    }

    ShaderEffect {
        anchors.fill: parent
        fragmentShader: Qt.resolvedUrl("refract.frag.qsb")
        property variant src: root.texture
        property vector2d itemSize: Qt.vector2d(width, height)
        property vector2d itemPos: {
            // re-evaluated as the shape moves or resizes
            void root.target.x; void root.target.y; void root.target.width; void root.target.height
            void root.windowX; void root.windowY; void root.follow
            const p = root.target.mapToItem(null, 0, 0)
            return Qt.vector2d(p.x + root.windowX, p.y + root.windowY)
        }
        property vector2d screenSize: Qt.vector2d(root.screenSize.width, root.screenSize.height)
        property real radius: root.radius
        property real rim: Math.min(18, Math.min(width, height) * 0.4)
        property real strength: root.strength
        property real rimOnly: root.live ? 1 : 0
    }
}
