import QtQuick
import Quickshell
import "services"
import "themes"

// Dynamic color: takes the accent from whatever wallpaper is showing, for
// presets that ask for it (Material You) and the Control Center's switch.
// Runs in the main shell; the other processes read the result from theme.json.
Scope {
    ColorQuantizer {
        // Only while the feature is on, since quantizing an image is not free.
        source: Material3.dynamicColor && Wallpaper.current !== ""
            ? "file://" + encodeURI(Wallpaper.current) : ""
        depth: 3            // 2^3 = 8 representative colors
        rescaleSize: 64     // downsample first; full-res adds cost, not accuracy

        onColorsChanged: {
            if (!Material3.dynamicColor || colors.length === 0) return
            // The most colourful sample, by chroma rather than saturation:
            // the dominant color of a photo is usually a grey sky, and a dark
            // shadow can be highly "saturated" without looking like a color.
            let best = colors[0]
            let bestScore = -1
            for (let i = 0; i < colors.length; i++) {
                const c = colors[i]
                const score = c.hsvSaturation * c.hsvValue
                if (score > bestScore) { bestScore = score; best = c }
            }
            // Take the hue, not the literal pixel, and push it into the band
            // the hand-picked accents sit in so it stays as legible as those.
            if (best.hsvHue < 0) return   // achromatic: no hue to work with
            Material3.setDynamicAccent(Qt.hsva(best.hsvHue,
                Math.max(0.42, Math.min(0.62, best.hsvSaturation)), 0.95, 1))
        }
    }
}
