pragma Singleton
import QtQuick
import QtQml
import Quickshell
import Quickshell.Io

// Design tokens. The palette, shape scale, glow and default font come from a
// preset in themes/presets/<id>.json. Which preset is active, plus the user's
// own tweaks on top of it (accent, mode, font, scales), live in theme.json.
//
// Role *structure* is M3 (see https://m3.material.io). A preset only supplies
// values for those roles, so every component keeps reading the same names
// whatever theme is picked. To make a new theme, copy a preset and edit it.
Singleton {
    id: root

    // ── Preset ───────────────────────────────────────────────────
    readonly property string defaultPresetId: "current"
    property string presetId: defaultPresetId
    // Parsed preset JSON. Every token below reads through it.
    property var preset: null
    // Set by setPreset(): once *that* preset has loaded, take its default
    // accent, font and dynamic-color choice instead of keeping the old
    // theme's, then persist. Holding the id rather than a flag means a reload
    // of some other preset (another process changed theme.json first) can't
    // consume it. Plain reloads leave the user's tweaks alone.
    property string _adoptDefaultsFor: ""

    FileView {
        id: presetFile
        path: Quickshell.shellPath("themes/presets/" + root.presetId + ".json")
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root._loadPreset(text())
        // A missing or misspelled preset falls back to the bundled default.
        // Deferred: changing `path` from inside this handler drops the new read.
        onLoadFailed: if (root.presetId !== root.defaultPresetId)
            Qt.callLater(() => root.presetId = root.defaultPresetId)
    }

    // Read both files synchronously the moment the singleton exists. The
    // singleton is created on first use, by the first component that wants a
    // color; without this the loads finish a few ms later and that first
    // frame renders with the fallback scheme. blockLoading makes these calls
    // wait for the read, and onLoaded runs before they return.
    Component.onCompleted: { themeFile.text(); presetFile.text() }
    function _loadPreset(raw) {
        let p
        try { p = JSON.parse(raw) } catch (e) {
            console.warn("theme preset " + presetId + " is not valid JSON: " + e)
            if (preset === null && presetId !== defaultPresetId)
                Qt.callLater(() => presetId = defaultPresetId)
            return
        }
        preset = p
        if (_adoptDefaultsFor === presetId) {
            _adoptDefaultsFor = ""
            accentKey    = p.defaultAccent || ""
            fontFamily   = p.font || fontFamily
            dynamicColor = !!p.dynamicColor
            // The last wallpaper's sample; DynamicAccent takes a new one.
            dynamicAccent = "transparent"
            // Each preset's shape scale is designed as-is; carrying another
            // theme's roundness multiplier over would distort it.
            shapeScale   = 1.0
            save()
            root.applyWallpaper()
        }
    }

    // Each preset names a background in themes/wallpapers, and may name another
    // for light mode ("wallpaperLight"). Applying a theme sets that image, the
    // same way Omarchy binds a background to a theme.
    signal wallpaperApplied()
    function wallpaperOf(p, dark) {
        const name = p ? ((!dark && p.wallpaperLight) || p.wallpaper || "") : ""
        return name ? Quickshell.shellPath("themes/wallpapers/" + name) : ""
    }
    // `onlyThemed` leaves a wallpaper the user picked by hand alone: a change
    // of mode swaps the image only while a theme's own one is showing.
    function applyWallpaper(onlyThemed) {
        const path = root.wallpaperOf(preset, darkMode)
        if (!path) return
        Quickshell.execDetached(["sh", "-c",
            (onlyThemed ? "awww query | grep -q '/themes/wallpapers/' && " : "")
            + "exec awww img \"$1\" --transition-type fade --transition-duration 0.8", "sh", path])
        root.wallpaperApplied()
    }
    function applyTheme(id) {
        if (!id) return
        if (id === presetId) root.applyWallpaper()
        else root.setPreset(id)
    }

    // ── Color roles (M3 dark/light schemes) ──────────────────────
    // NOTE: M3's "on<Role>" (text/icon-on-top-of-role) colors live under
    // the `on` sub-object (`Material3.on.primary`, etc) rather than as
    // sibling `onPrimary` properties — QML reserves `on<Capitalized>` as
    // signal-handler syntax, so `primary` + `onPrimary` in the same object
    // is a hard parse error ("Cannot assign a value to a signal").
    //
    // "light" | "dark" | "auto". Auto follows the clock.
    property string themeMode: "dark"

    // Sampled by the timer below rather than read from the clock directly, so
    // the binding actually re-evaluates as time passes.
    property bool _dayTime: true

    readonly property bool darkMode:
        themeMode === "auto" ? !_dayTime : themeMode !== "light"

    Timer {
        interval: 60000
        running: root.themeMode === "auto"
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            const h = new Date().getHours()
            root._dayTime = h >= 7 && h < 19
        }
    }

    // Every role a preset scheme must define, as a neutral stand-in for the
    // instant before a preset is parsed (and for a preset with missing
    // roles), so no binding ever sees an undefined color. Written as one
    // literal on purpose: a binding that read another property here could
    // run before that property existed during startup, fail, and never
    // re-run. The export below takes its role list from these keys.
    readonly property var _fallbackScheme: ({
        primary: "#000000", primaryContainer: "#000000",
        secondary: "#000000", secondaryContainer: "#000000",
        tertiary: "#000000", tertiaryContainer: "#000000",
        error: "#000000", errorContainer: "#000000",
        success: "#000000", info: "#000000",
        background: "#000000", surface: "#000000", surfaceVariant: "#000000",
        outline: "#808080", outlineVariant: "#404040",
        surfaceContainerLowest: "#000000", surfaceContainerLow: "#000000",
        surfaceContainer: "#000000", surfaceContainerHigh: "#000000",
        surfaceContainerHighest: "#000000",
        on: {
            primary: "#ffffff", primaryContainer: "#ffffff",
            secondary: "#ffffff", secondaryContainer: "#ffffff",
            tertiary: "#ffffff", tertiaryContainer: "#ffffff",
            error: "#ffffff", errorContainer: "#ffffff",
            background: "#ffffff", surface: "#ffffff", surfaceVariant: "#ffffff"
        }
    })
    readonly property var _scheme: {
        const src = preset ? (darkMode ? preset.dark : preset.light) : null
        if (!src) return _fallbackScheme
        const s = Object.assign({}, _fallbackScheme, src)
        s.on = Object.assign({}, _fallbackScheme.on, src.on || {})
        return s
    }

    // ── Accent ───────────────────────────────────────────────────
    // The Appearance section's swatches choose one of the preset's accents.
    // They are all picked to stay legible on that preset's greys.
    readonly property var accents: preset && preset.accents ? preset.accents : []

    property string accentKey: ""
    // Set by the wallpaper quantizer when "Dynamic color" is on; empty means
    // the chosen `accentKey` wins.
    property color dynamicAccent: "transparent"
    property bool dynamicColor: false

    readonly property color accentColor: {
        if (dynamicColor && dynamicAccent.a > 0) return dynamicAccent
        for (let i = 0; i < accents.length; i++)
            if (accents[i].key === accentKey) return accents[i].color
        return _scheme.primary
    }

    // Presets can wash their neutrals with a little of the accent, which is
    // what makes Material You surfaces follow the wallpaper. 0 leaves the
    // preset's greys exactly as written.
    readonly property real surfaceTint: preset && preset.surfaceTint ? preset.surfaceTint : 0
    function _tinted(c) {
        return surfaceTint > 0 ? Qt.tint(c, withAlpha(primary, surfaceTint)) : c
    }

    // Accents are picked against dark greys. On a light surface the preset's own
    // light primary stands in for its default accent, and any other accent is
    // deepened until it reads as text.
    function _luminance(col) {
        const c = Qt.color(col)
        const f = v => v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)
        return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b)
    }
    function _deepened(col) {
        const c = Qt.color(col), ground = _luminance(_scheme.surface) + 0.05
        let out = c
        for (let v = 0.8; v > 0.2; v -= 0.04) {
            out = Qt.hsva(Math.max(0, c.hsvHue), Math.min(1, c.hsvSaturation * 1.5), v, 1)
            if (ground / (_luminance(out) + 0.05) >= 4.5) break
        }
        return out
    }
    readonly property bool _ownAccent: !(dynamicColor && dynamicAccent.a > 0)
        && (!preset || accentKey === "" || accentKey === preset.defaultAccent)

    readonly property color primary:               darkMode ? accentColor
        : _ownAccent ? _scheme.primary : _deepened(accentColor)
    // Derived rather than listed per accent: a container is just the accent
    // sunk into the background.
    readonly property color primaryContainer:      darkMode
        ? Qt.darker(accentColor, 2.6)
        : _ownAccent ? _scheme.primaryContainer : Qt.tint(_scheme.surface, withAlpha(primary, 0.24))
    readonly property color secondary:             _scheme.secondary
    readonly property color secondaryContainer:    _scheme.secondaryContainer
    readonly property color tertiary:              _scheme.tertiary
    readonly property color tertiaryContainer:     _scheme.tertiaryContainer
    readonly property color error:                 _scheme.error
    readonly property color errorContainer:        _scheme.errorContainer
    readonly property color background:            _tinted(_scheme.background)
    readonly property color surface:               _tinted(_scheme.surface)
    readonly property color surfaceVariant:        _tinted(_scheme.surfaceVariant)
    readonly property color outline:               _scheme.outline
    readonly property color outlineVariant:        _scheme.outlineVariant
    // Status hues beyond the M3 roles: gauges need more than one "fine"
    // colour to ramp through, and connectivity reads better in a cool hue.
    readonly property color success:               _scheme.success
    readonly property color info:                  _scheme.info

    readonly property var on: _scheme.on

    readonly property color surfaceContainerLowest:  _tinted(_scheme.surfaceContainerLowest)
    readonly property color surfaceContainerLow:     _tinted(_scheme.surfaceContainerLow)
    readonly property color surfaceContainer:        _tinted(_scheme.surfaceContainer)
    readonly property color surfaceContainerHigh:    _tinted(_scheme.surfaceContainerHigh)
    readonly property color surfaceContainerHighest: _tinted(_scheme.surfaceContainerHighest)

    // ── Shape scale (corner radius, dp) ──────────────────────────
    // Base radii come from the preset ([xs, sm, md, lg, xl]); every token is
    // multiplied by `shapeScale`, the Control Center's "Corner roundness"
    // slider. `shapeFull` is exempt: it is a "capsule" sentinel, not a
    // measurement, and scaling it would turn pills into rounded rectangles.
    readonly property var _shape: preset && preset.shape ? preset.shape : [1, 2, 3, 4, 8]
    readonly property int shapeXS:   Math.round(_shape[0] * shapeScale)
    readonly property int shapeSM:   Math.round(_shape[1] * shapeScale)
    readonly property int shapeMD:   Math.round(_shape[2] * shapeScale)
    readonly property int shapeLG:   Math.round(_shape[3] * shapeScale)
    readonly property int shapeXL:   Math.round(_shape[4] * shapeScale)
    readonly property int shapeFull: 999

    // ── Glow ─────────────────────────────────────────────────────
    // Halos are faked with stacked translucent rectangles (see Glow.qml)
    // rather than a MultiEffect blur pass — the bar repaints on every clock
    // tick and a real blur on a layered item costs a texture round-trip each
    // frame. Presets without a glow switch it off entirely.
    readonly property var _glow: preset && preset.glow ? preset.glow : ({})
    readonly property int  glowSpread:    _glow.spread || 0
    readonly property real glowStrength:  _glow.strength || 0
    readonly property bool glowEnabled:   !!_glow.enabled

    // ── Effects ──────────────────────────────────────────────────
    // `chromeEdges`: lit glass edges on panels and controls (ChromeEdge) and
    // on app windows (effects/EdgeLight). Only presets that ask get them.
    readonly property var _effects: preset && preset.effects ? preset.effects : ({})
    readonly property bool chromeEdges: !!_effects.chromeEdges

    // ── Glass ────────────────────────────────────────────────────
    // Fill for the dock and the glass cards that hang from the menu bar (see
    // components/Glass), thin enough that Hyprland's blur of what is behind
    // shows through. Dark mode is smoked glass in the theme's own hue, light
    // mode frosted glass in its paper colour.
    readonly property color glassTint: darkMode
        ? withAlpha(surfaceContainer, 0.7) : withAlpha(surface, 0.82)
    readonly property color glassBorder: darkMode ? Qt.rgba(1, 1, 1, 0.14) : withAlpha(on.surface, 0.16)
    // What is drawn on that glass. `glassInk` is for text and icons;
    // `glassFill(a)` is a wash of the same for hovers, wells and hairlines.
    readonly property color glassInk: on.surface
    readonly property color glassWash: darkMode ? "#ffffff" : on.surface
    function glassFill(a) { return withAlpha(glassWash, a) }
    // Secondary text.
    readonly property color glassDim: withAlpha(on.surface, darkMode ? 0.62 : 0.72)
    // Corner character of the glass cards: a preset's "glassRadius" scales the
    // sizes the cards were drawn with (Gruvbox is hard-edged, Material You soft).
    readonly property real _glassRadius: (preset && preset.glassRadius ? preset.glassRadius : 1) * shapeScale
    function glassRadius(r) { return Math.max(1, Math.round(r * _glassRadius)) }

    // Mutable user-tunable shape/motion overrides — exposed (and edited)
    // from the Control Center's Appearance → "Shape & motion" controls.
    // `reduceMotion` is a global hint consumers can check to skip/shorten
    // spring & easing animations.
    property real shapeScale: 1.0
    property bool reduceMotion: false

    // ── Type scale (family + size) ───────────────────────────────
    // The preset supplies the default face; the Appearance section's font
    // picker overrides it.
    property string fontFamily:     "JetBrainsMono Nerd Font"
    // Numbers, labels and other tabular text. A preset can name its own
    // monospace face ("fontMono"); otherwise it follows the interface font.
    readonly property string fontFamilyMono: preset && preset.fontMono ? preset.fontMono : fontFamily

    // Fonts bundled with a preset ("fonts": paths under the shell dir), so a
    // theme works on a machine that doesn't have them installed.
    Instantiator {
        model: root.preset && root.preset.fonts ? root.preset.fonts : []
        delegate: FontLoader {
            required property string modelData
            source: Quickshell.shellPath(modelData)
        }
    }
    // Icon set: Material Symbols by default; a preset can ask for Lucide
    // ("icons": "lucide"), a thin line set bundled in assets/fonts (ISC).
    // Lucide also stands in when Material Symbols isn't installed, which would
    // otherwise leave every icon an empty box.
    readonly property bool _symbolsInstalled: Qt.fontFamilies().indexOf("Material Symbols Rounded") >= 0
    readonly property bool lucideIcons: (!_symbolsInstalled || !!(preset && preset.icons === "lucide"))
        && lucideFont.status === FontLoader.Ready
    readonly property string iconFontFamily: lucideIcons ? lucideFont.name : "Material Symbols Rounded"
    FontLoader { id: lucideFont; source: Quickshell.shellPath("assets/fonts/lucide.ttf") }

    // Multiplies the whole type scale — the Appearance section's "Font size"
    // slider.
    property real fontScale: 1.0

    readonly property int displaySize:  Math.round(28 * fontScale)
    readonly property int headlineSize: Math.round(20 * fontScale)
    readonly property int titleSize:    Math.round(15 * fontScale)
    readonly property int bodySize:     Math.round(13 * fontScale)
    readonly property int labelSize:    Math.round(11 * fontScale)

    // ── Motion (M3 easing & duration tokens) ─────────────────────
    // https://m3.material.io/styles/motion/easing-and-duration
    readonly property var easingStandard:            [0.2, 0.0, 0.0, 1.0, 1, 1]
    readonly property var easingStandardAccelerate:  [0.3, 0.0, 1.0, 1.0, 1, 1]
    readonly property var easingStandardDecelerate:  [0.0, 0.0, 0.0, 1.0, 1, 1]
    readonly property var easingEmphasizedAccelerate:[0.3, 0.0, 0.8, 0.15, 1, 1]
    readonly property var easingEmphasizedDecelerate:[0.05, 0.7, 0.1, 1.0, 1, 1]

    // Collapsing the duration tokens to zero is what gives `reduceMotion`
    // teeth: nearly every Behavior/animation in the shell is timed from these.
    readonly property int durationShort:     reduceMotion ? 0 : 90
    readonly property int durationMedium:    reduceMotion ? 0 : 160
    readonly property int durationLong:      reduceMotion ? 0 : 250
    readonly property int durationExtraLong: reduceMotion ? 0 : 340

    // Spring tuning for physical, bouncy M3 "emphasized" transforms
    // (QtQuick SpringAnimation: spring ~ stiffness, damping ~ friction)
    readonly property real springMass:    1.0
    readonly property real springStiffness: 6.0
    readonly property real springDamping:  0.72

    // ── Load ramp ────────────────────────────────────────────────
    // Shared by every 0..1 utilisation gauge (CPU, memory, disk) so they all
    // grade identically: green while healthy, then yellow, amber and finally
    // red.
    function loadColor(fraction) {
        if (fraction >= 0.85) return error
        if (fraction >= 0.60) return primary
        if (fraction >= 0.35) return tertiary
        return success
    }

    // ── Notification urgency → accent color mapping ──────────────
    readonly property color urgencyLow:      outline
    readonly property color urgencyNormal:   primary
    readonly property color urgencyCritical: error

    // NotificationUrgency enum: Low=0, Normal=1, Critical=2
    function urgencyColor(level) {
        if (level === 0) return urgencyLow
        if (level === 2) return urgencyCritical
        return urgencyNormal
    }

    // ── State-layer opacities (M3 interaction states) ────────────
    readonly property real stateHover:   0.08
    readonly property real statePress:   0.12
    readonly property real stateFocus:   0.10
    readonly property real stateDisable: 0.38

    // ── Persistence ──────────────────────────────────────────────
    // Appearance choices live in their own file so they survive a restart.
    // Kept inside this singleton rather than a services/Settings singleton on
    // purpose: several services import themes, and a themes→services import
    // would close a module cycle that QML resolves badly.
    FileView {
        id: themeFile
        path: Quickshell.shellPath("theme.json")
        // Missing until the first save; defaults apply.
        printErrors: false
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        adapter: JsonAdapter {
            id: themeConfig
            property string preset: "current"
            property string accent: "orange"
            property string mode: "dark"        // "light" | "dark" | "auto"
            property bool dynamicColor: false
            // Sampled from the wallpaper by the control center. Written here
            // so every other shell process picks it up through watchChanges.
            property string dynamicAccent: ""
            property string fontFamily: "JetBrainsMono Nerd Font"
            property real fontScale: 1.0
            property real shapeScale: 1.0
            property bool reduceMotion: false
        }
        onLoaded: {
            presetId        = themeConfig.preset
            accentKey       = themeConfig.accent
            themeMode       = themeConfig.mode
            dynamicColor    = themeConfig.dynamicColor
            dynamicAccent   = themeConfig.dynamicAccent !== ""
                ? themeConfig.dynamicAccent : "transparent"
            fontFamily      = themeConfig.fontFamily
            fontScale       = themeConfig.fontScale
            shapeScale      = themeConfig.shapeScale
            reduceMotion    = themeConfig.reduceMotion
        }
    }

    function save() {
        themeConfig.preset       = presetId
        themeConfig.accent       = accentKey
        themeConfig.mode         = themeMode
        themeConfig.dynamicColor = dynamicColor
        themeConfig.dynamicAccent = dynamicAccent.a > 0 ? String(dynamicAccent) : ""
        themeConfig.fontFamily   = fontFamily
        themeConfig.fontScale    = fontScale
        themeConfig.shapeScale   = shapeScale
        themeConfig.reduceMotion = reduceMotion
        themeFile.writeAdapter()
        exportTimer.restart()
    }

    function setPreset(id) {
        if (id === presetId) return
        _adoptDefaultsFor = id
        presetId = id
    }
    function setAccent(key)   { accentKey = key;   save() }
    function setFont(family)  { fontFamily = family; save() }
    function setFontScale(v)  { fontScale = v;     save() }
    function setShapeScale(v) { shapeScale = v;    save() }
    function setReduceMotion(v) { reduceMotion = v; save() }
    function setDynamicColor(v) { dynamicColor = v; save() }
    function setDynamicAccent(c) { dynamicAccent = c; save() }
    function setThemeMode(mode) {
        if (["light", "dark", "auto"].indexOf(mode) < 0) return
        const was = darkMode
        themeMode = mode
        save()
        if (darkMode !== was) root.applyWallpaper(true)
    }
    // Set by the main shell only. "Auto" flips by the clock with nothing saved,
    // so one process has to pass that on to the wallpaper and the other apps.
    property bool leader: false
    onDarkModeChanged: {
        if (!leader || themeMode !== "auto") return
        exportTimer.restart()
        root.applyWallpaper(true)
    }
    // `darkMode` is derived from `themeMode`, so it can't be assigned to
    // directly. Toggling from "auto" pins the mode to whichever scheme is the
    // opposite of what's showing.
    function toggleDark()      { setThemeMode(darkMode ? "light" : "dark") }

    // ── Export to the rest of the desktop ────────────────────────
    // Hyprland borders, hyprlock and kitty can't read QML, so after every
    // saved change the *resolved* palette (accent, tint and mode already
    // applied) is handed to scripts/apply-theme.py, which renders it into
    // files those programs include. Resolving here keeps the logic in one
    // place instead of re-implementing it in Python.
    function _hex(c) {
        const col = Qt.color(c)
        const h = v => ("0" + Math.round(v * 255).toString(16)).slice(-2)
        return "#" + h(col.r) + h(col.g) + h(col.b)
    }

    function exportPalette() {
        const out = { preset: presetId, mode: darkMode ? "dark" : "light", font: fontFamily,
            rounding: shapeLG, chromeEdges: chromeEdges, on: {} }
        for (const r of Object.keys(_fallbackScheme)) if (r !== "on") out[r] = _hex(root[r])
        for (const k in on) out.on[k] = _hex(on[k])
        const term = preset && preset.terminal ? preset.terminal : {}
        out.terminal = (darkMode ? term.dark : term.light) || term.dark || null
        // Kitty options the design owns (font, opacity, background image,
        // tab style). Written after the colors, so they win over kitty.conf.
        out.kitty = preset && preset.kitty ? preset.kitty : {}
        // The theme's shell prompt (a starship config file in the shell dir).
        out.starship = preset && preset.starship ? Quickshell.shellPath(preset.starship) : ""
        // Bundled font files, so the export can install them for apps (kitty)
        // that only see system fonts.
        out.fonts = (preset && preset.fonts ? preset.fonts : []).map(f => Quickshell.shellPath(f))
        return out
    }

    // Debounced: a slider drag or a burst of wallpaper samples should cost
    // one export, not dozens.
    Timer {
        id: exportTimer
        interval: 400
        onTriggered: {
            // Starting a Process that is still running does nothing, which
            // would leave the apps on the theme before this one.
            if (exportProc.running) { exportProc.again = true; return }
            exportProc.command = ["python3", Quickshell.shellPath("scripts/apply-theme.py"),
                JSON.stringify(root.exportPalette())]
            exportProc.running = true
        }
    }
    Process {
        id: exportProc
        property bool again: false
        onExited: if (again) { again = false; exportTimer.restart() }
        stderr: StdioCollector { onStreamFinished: if (text.trim() !== "") console.warn("apply-theme: " + text.trim()) }
    }

    // ── Helpers ──────────────────────────────────────────────────
    // Accepts a color or a color string: the preset's `on` roles are plain
    // strings from JSON, and reading .r/.g/.b off a string gave an invalid
    // (transparent) color, which silently hid every fill built this way.
    function withAlpha(col, a) {
        const c = Qt.color(col)
        return Qt.rgba(c.r, c.g, c.b, a)
    }

    function bezier(curve) {
        return curve
    }

    // Material Symbols Rounded codepoints, keyed by icon name (ligature-free
    // lookup so we don't depend on shaping support in the QML text engine).
    readonly property var icons: ({
        // connectivity
        wifi:                "",
        wifi_off:            "",
        signal_wifi_off:     "",
        bluetooth:           "",
        bluetooth_disabled:  "",
        bluetooth_searching: "",
        bluetooth_connected: "",
        wifi_find:           "",
        link_off:            "",
        refresh:             "",
        progress_activity:   "",
        lock_open:           "",
        key:                 "",
        visibility:          "",
        visibility_off:      "",
        delete_forever:      "",
        cancel:              "",
        radio_checked:       "",
        radio_unchecked:     "",

        // audio output device types, for the sink picker
        headphones:          "",
        speaker:             "",
        speaker_group:       "",
        devices:             "",
        tv:                  "",
        computer:            "",
        watch:               "",
        airplane:            "",
        router:              "",

        // audio
        volume_up:           "",
        volume_down:         "",
        volume_off:          "",
        mic:                 "",
        mic_off:             "",

        // power / battery
        battery_full:        "",
        battery_charging:    "",
        battery_alert:       "",
        battery_unknown:     "",
        battery_android_0:     "\uf30d",
        battery_android_1:     "\uf30c",
        battery_android_2:     "\uf30b",
        battery_android_3:     "\uf30a",
        battery_android_4:     "\uf309",
        battery_android_5:     "\uf308",
        battery_android_6:     "\uf307",
        battery_android_full:  "\uf304",
        // Horizontal charging glyph from the same `battery_android_*` family
        // as the level icons above. The older `battery_charging_full`
        // (\ue1a3) is drawn upright, so using it for the charging state made
        // the bar's battery visibly rotate the moment a charger was plugged
        // in \u2014 same size, different axis.
        battery_android_bolt:  "\uf305",
        battery_charging_full: "\ue1a3",
        bolt:                "",
        power:               "",
        restart:             "",
        lock:                "",
        logout:              "",

        // system
        memory:              "",
        speed:               "",
        storage:             "",
        monitoring:          "",

        // brightness / theme
        brightness:          "",
        brightness_high:     "",
        brightness_low:      "",
        dark_mode:           "",
        contrast:            "\ueb37",
        light_mode:          "",
        dnd:                 "",

        // notifications
        notifications:       "",
        notifications_off:   "",

        // media
        play:                "",
        pause:               "",
        stop:                "",
        skip_next:           "",
        skip_prev:           "",
        shuffle:             "",
        repeat:              "",
        repeat_one:          "\ue041",
        timer:               "\ue425",
        music_note:          "",
        album:               "",

        // navigation / chrome
        expand_more:         "",
        expand_less:         "",
        chevron_right:       "",
        chevron_left:        "",
        arrow_drop_down:     "",
        close:               "",
        settings:            "",
        tune:                "",
        apps:                "",
        search:              "",
        schedule:            "",
        calendar:            "",
        drag_handle:         "",
        circle:              "",
        info:                "",
        warning:             "",
        error:               "",
        check_circle:        "",

        // notification actions / inline reply
        send:                "\ue163",
        reply:               "\ue15e",
        delete_sweep:        "\ue16c",
        done:                "\ue876",
        check:               "\ue668",

        // Control Center
        add:                 "\ue145",
        edit:                "\ue3c9",
        monitor:             "\ue30c",
        keyboard:            "\ue312",
        mouse:               "\ue323",
        touchpad:            "\ue9d6",
        palette:             "\ue40a",
        straighten:          "\ue41c",
        font_download:       "\ue167",

        // Clipboard
        content_paste:       "\ue14f",
        content_copy:        "\ue14d",
        delete:              "\ue872",
        link:                "\ue157",
        image:               "\ue3f4",
        notes:               "\ue26c",
        folder:              "\ue2c7",
        push_pin:            "\uf10d",
    })

    // Lucide codepoints for the same names as `icons` above.
    readonly property var lucide: ({
        wifi: "\ue1ad",
        wifi_off: "\ue1ae",
        signal_wifi_off: "\ue1ae",
        bluetooth: "\ue060",
        bluetooth_disabled: "\ue1b8",
        bluetooth_searching: "\ue1b9",
        bluetooth_connected: "\ue1b7",
        wifi_find: "\ue154",
        link_off: "\ue19b",
        refresh: "\ue148",
        progress_activity: "\ue10d",
        lock_open: "\ue10f",
        key: "\ue4a7",
        visibility: "\ue0be",
        visibility_off: "\ue0bf",
        delete_forever: "\ue18d",
        cancel: "\ue088",
        radio_checked: "\ue348",
        radio_unchecked: "\ue07a",
        headphones: "\ue0f4",
        speaker: "\ue169",
        speaker_group: "\ue169",
        devices: "\ue3a5",
        tv: "\ue194",
        computer: "\ue120",
        watch: "\ue1ac",
        airplane: "\ue1dd",
        router: "\ue3c2",
        volume_up: "\ue1aa",
        volume_down: "\ue1a9",
        volume_off: "\ue1ab",
        mic: "\ue11b",
        mic_off: "\ue11c",
        battery_full: "\ue059",
        battery_charging: "\ue058",
        battery_alert: "\ue3af",
        battery_unknown: "\ue057",
        battery_android_0: "\ue057",
        battery_android_1: "\ue05a",
        battery_android_2: "\ue05a",
        battery_android_3: "\ue05b",
        battery_android_4: "\ue05b",
        battery_android_5: "\ue059",
        battery_android_6: "\ue059",
        battery_android_full: "\ue059",
        battery_android_bolt: "\ue058",
        battery_charging_full: "\ue058",
        bolt: "\ue1b3",
        power: "\ue143",
        restart: "\ue14c",
        lock: "\ue10e",
        logout: "\ue111",
        memory: "\ue449",
        speed: "\ue1be",
        storage: "\ue0f0",
        monitoring: "\ue038",
        brightness: "\ue17b",
        brightness_high: "\ue17b",
        brightness_low: "\ue298",
        dark_mode: "\ue121",
        contrast: "\ue0a1",
        light_mode: "\ue17b",
        dnd: "\ue083",
        notifications: "\ue05d",
        notifications_off: "\ue05e",
        play: "\ue13f",
        pause: "\ue131",
        stop: "\ue16a",
        skip_next: "\ue163",
        skip_prev: "\ue162",
        shuffle: "\ue161",
        repeat: "\ue149",
        repeat_one: "\ue1fc",
        timer: "\ue1df",
        music_note: "\ue125",
        album: "\ue498",
        expand_more: "\ue071",
        expand_less: "\ue074",
        chevron_right: "\ue073",
        chevron_left: "\ue072",
        arrow_drop_down: "\ue071",
        close: "\ue1b1",
        settings: "\ue157",
        tune: "\ue299",
        apps: "\ue104",
        search: "\ue154",
        schedule: "\ue08b",
        calendar: "\ue067",
        drag_handle: "\ue0ed",
        circle: "\ue07a",
        info: "\ue0fe",
        warning: "\ue192",
        error: "\ue07b",
        check_circle: "\ue225",
        send: "\ue155",
        reply: "\ue229",
        delete_sweep: "\ue18c",
        done: "\ue070",
        check: "\ue070",
        add: "\ue140",
        edit: "\ue1f8",
        monitor: "\ue120",
        keyboard: "\ue283",
        mouse: "\ue28d",
        touchpad: "\ue122",
        palette: "\ue1dc",
        straighten: "\ue14e",
        font_download: "\ue197",
        content_paste: "\ue089",
        content_copy: "\ue0a2",
        delete: "\ue18d",
        link: "\ue107",
        image: "\ue0f9",
        notes: "\ue3ee",
        folder: "\ue0dc",
        push_pin: "\ue258",
    })

    function icon(name) {
        const set = lucideIcons ? lucide : icons
        return set[name] !== undefined ? set[name] : set.circle
    }
}
