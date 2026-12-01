pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "WorldCities.js" as Cities

// Saved places for the world clock, their time at one shared instant, and
// the current weather there. One instance backs the panel on every screen.
//
// Times come from scripts/world-clock.py because QML only formats times in
// the system timezone. Weather is one Open-Meteo request for all places; a
// failed request leaves the clocks working and the weather blank.
Singleton {
    id: root

    // [{ name, tz, lat, lon }], in the order they were added.
    property var cities: []
    // "" follows the live clock. "HH:MM" compares that home time today.
    property string compareAt: ""
    // { tz, time, date } for the system timezone, at the shared instant.
    property var home: ({ tz: "", time: "", date: "" })
    // Timezone name → { ok, time, day, diff }.
    property var zones: ({})
    // "lat,lon" → { temp, code }.
    property var weather: ({})

    readonly property string homeName: root.home.tz !== ""
        ? root.home.tz.split("/").pop().replace(/_/g, " ") : "Local time"

    property bool _timesQueued: false
    property bool _weatherQueued: false
    property var _weatherPlaces: []
    property string _weatherKey: ""
    property double _weatherAt: 0

    // ── Saved places ─────────────────────────────────────────────
    FileView {
        id: store
        path: Quickshell.shellPath("world-clock.json")
        // Missing until the first change; the defaults below apply.
        printErrors: false
        onLoaded: root._load(text())
        onLoadFailed: root._load("")
    }

    function _defaults() {
        return ["New York", "London", "Tokyo"].map(name => root._entry(Cities.byName(name)))
    }

    function _entry(place) {
        return { name: place.name, tz: place.tz, lat: place.lat, lon: place.lon }
    }

    function _load(raw) {
        let saved = null
        try {
            const parsed = JSON.parse(raw)
            if (parsed && Array.isArray(parsed.cities)) saved = parsed.cities
        } catch (e) {}
        root.cities = saved
            ? saved.filter(c => c && typeof c.name === "string" && typeof c.tz === "string")
            : root._defaults()
        root.refresh()
    }

    function _save() {
        store.setText(JSON.stringify({ cities: root.cities }, null, 2) + "\n")
    }

    function has(place) {
        return root.cities.some(c => c.name === place.name && c.tz === place.tz)
    }

    function add(place) {
        if (!place || root.has(place)) return
        root.cities = root.cities.concat([root._entry(place)])
        root._save()
        root.refresh()
        root.refreshWeather(true)
    }

    function remove(index) {
        if (index < 0 || index >= root.cities.length) return
        const next = root.cities.slice()
        next.splice(index, 1)
        root.cities = next
        root._save()
    }

    // Places matching what was typed, without the ones already saved.
    function search(query) {
        return Cities.search(query).filter(place => !root.has(place)).slice(0, 6)
    }

    // ── Times ────────────────────────────────────────────────────
    // "9", "9:30", "930", "9pm", "9:30 pm", "21:15" → "HH:MM", or "" when
    // the text is not a time.
    function parseTime(text) {
        const match = /^\s*(\d{1,2})(?:[:.]?(\d{2}))?\s*(?:([ap])\.?m?\.?)?\s*$/i.exec(String(text || ""))
        if (!match) return ""
        let hour = parseInt(match[1], 10)
        const minute = match[2] ? parseInt(match[2], 10) : 0
        if (minute > 59) return ""
        if (match[3]) {
            if (hour < 1 || hour > 12) return ""
            hour = hour % 12 + (match[3].toLowerCase() === "p" ? 12 : 0)
        } else if (hour > 23) {
            return ""
        }
        return (hour < 10 ? "0" : "") + hour + ":" + (minute < 10 ? "0" : "") + minute
    }

    function setCompare(hhmm) {
        if (root.compareAt === hhmm) return
        root.compareAt = hhmm
        root.refresh()
    }

    function refresh() {
        if (timeProc.running) {
            root._timesQueued = true
            return
        }
        const command = ["python3", Quickshell.shellPath("scripts/world-clock.py")]
        if (root.compareAt !== "") command.push("--at", root.compareAt)
        for (let i = 0; i < root.cities.length; i++) command.push(root.cities[i].tz)
        timeProc.command = command
        timeProc.running = true
    }

    Process {
        id: timeProc
        stdout: StdioCollector {
            onStreamFinished: {
                let result = null
                try { result = JSON.parse(text) } catch (e) {}
                if (!result || !result.home || !Array.isArray(result.zones)) return
                const zones = {}
                for (let i = 0; i < result.zones.length; i++) zones[result.zones[i].tz] = result.zones[i]
                root.home = result.home
                root.zones = zones
            }
        }
        // A change that arrived mid-run (a new city, a new compare time) runs next.
        onExited: {
            if (!root._timesQueued) return
            root._timesQueued = false
            root.refresh()
        }
    }

    // ── Weather ──────────────────────────────────────────────────
    function weatherFor(city) {
        return root.weather[city.lat + "," + city.lon] || null
    }

    // WMO weather codes, grouped into the few words a clock row has room for.
    function condition(code) {
        if (code === 0) return "Clear"
        if (code === 1) return "Mostly clear"
        if (code === 2) return "Partly cloudy"
        if (code === 3) return "Cloudy"
        if (code === 45 || code === 48) return "Fog"
        if (code >= 51 && code <= 57) return "Drizzle"
        if (code >= 61 && code <= 67) return "Rain"
        if (code >= 71 && code <= 77) return "Snow"
        if (code >= 80 && code <= 82) return "Showers"
        if (code === 85 || code === 86) return "Snow showers"
        if (code >= 95) return "Thunderstorm"
        return ""
    }

    // Fetches when the places changed or the last answer is over 15 minutes
    // old. `force` skips that check.
    function refreshWeather(force) {
        const places = root.cities.filter(c => typeof c.lat === "number" && typeof c.lon === "number")
        if (places.length === 0) return
        const key = places.map(c => c.lat + "," + c.lon).join("|")
        const fresh = Date.now() - root._weatherAt < 15 * 60 * 1000
        if (!force && fresh && key === root._weatherKey) return
        if (weatherProc.running) {
            root._weatherQueued = true
            return
        }
        root._weatherPlaces = places
        root._weatherKey = key
        weatherProc.command = ["curl", "-fsS", "--max-time", "8",
            "https://api.open-meteo.com/v1/forecast?latitude=" + places.map(c => c.lat).join(",")
            + "&longitude=" + places.map(c => c.lon).join(",")
            + "&current=temperature_2m,weather_code"]
        weatherProc.running = true
    }

    Process {
        id: weatherProc
        stdout: StdioCollector {
            onStreamFinished: {
                let result = null
                try { result = JSON.parse(text) } catch (e) {}
                if (!result) return
                // One place answers with an object, several with a list in
                // the order they were asked for.
                const list = Array.isArray(result) ? result : [result]
                const next = {}
                for (let i = 0; i < list.length && i < root._weatherPlaces.length; i++) {
                    const now = list[i] ? list[i].current : null
                    if (!now || typeof now.temperature_2m !== "number") continue
                    const place = root._weatherPlaces[i]
                    next[place.lat + "," + place.lon] = { temp: now.temperature_2m, code: now.weather_code }
                }
                root.weather = next
                root._weatherAt = Date.now()
            }
        }
        onExited: {
            if (!root._weatherQueued) return
            root._weatherQueued = false
            root.refreshWeather(true)
        }
    }
}
