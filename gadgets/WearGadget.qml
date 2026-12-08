import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.config
import qs.components

// What to wear: from the weather between now and about 9 hours on (wttr.in, no account; it finds
// you by your connection), a suggestion and why, plus what to bring: an umbrella, boots, something
// windproof, sunglasses, a layer for later. Every 30 minutes, a minute apart until the first works.
// °F or °C follows your locale.
Gadget {
    id: wear
    key: "wear"
    w: 236
    h: Math.max(48, col.implicitHeight)

    readonly property bool imperial: Qt.locale().measurementSystem !== Locale.MetricSystem
    readonly property string unit: imperial ? "F" : "C"
    property var now: null        // { temp, feels, desc, code, night }
    property var hours: []        // the next ~9 hours: [{ hour, feels, rain, snow, wind, uv, night }]

    // Rain: falling now, or likely (40% or more) in the next 9 hours, from when
    readonly property var wet: {
        if (!now) return null
        if (now.raining) return { now: true, chance: 100, hour: -1 }
        const h = hours.find(h => Number(h.rain) >= 40)
        return h ? { now: false, chance: Number(h.rain), hour: h.hour } : null
    }
    property bool failed: false

    // ---- the suggestion ----
    function toC(t) { return imperial ? (t - 32) * 5 / 9 : t }
    // The coldest it feels while you're out: now and the coming hours
    readonly property var coldest: {
        if (!now) return null
        let c = { feels: Number(now.feels), hour: -1 }
        for (const h of hours) if (Number(h.feels) < c.feels) c = { feels: Number(h.feels), hour: h.hour }
        return c
    }
    readonly property var outfit: {
        if (!coldest) return null
        const c = toC(coldest.feels)
        // Icons: mitten, hanger, V-neck, crew T-shirt, sun (Nerd Font: fa-mitten, md-…)
        // In the rain, jacket weather wants a waterproof one; warmer, the umbrella does
        if (wet && c >= 0 && c < 7) return { what: "Waterproof coat", more: "", icon: "\u{F02C8}" }
        if (wet && c >= 7 && c < 20) return { what: "Rain jacket", more: "", icon: "\u{F02C8}" }
        return c < 0 ? { what: "Heavy coat", more: "gloves and a hat", icon: "\uEF58" }
             : c < 7 ? { what: "Warm jacket", more: "", icon: "\u{F02C8}" }
             : c < 14 ? { what: "Light jacket", more: "or a hoodie", icon: "\u{F02C8}" }
             : c < 20 ? { what: "Long sleeves", more: "", icon: "\u{F0A7C}" }
             : c < 27 ? { what: "T-shirt", more: "", icon: "\u{F0A7B}" }
             : { what: "Shorts and a T-shirt", more: "", icon: "\u{F0599}" }
    }
    // Why: how it feels now, and when it's coldest if that's later
    readonly property string reason: !coldest ? ""
        : "Feels " + now.feels + "° now" + (coldest.hour >= 0 && coldest.feels <= Number(now.feels) - 2
            ? ", " + coldest.feels + "° by " + hourLabel(coldest.hour) : "")
    // What to bring, most important first
    readonly property var extras: {
        if (!now) return []
        const out = []
        const most = k => Math.max(0, ...hours.map(h => Number(h[k])))
        const snow = most("snow")
        const wind = Math.max(Number(now.wind), most("wind"))                   // km/h
        const uv = Math.max(0, ...hours.filter(h => !h.night).map(h => Number(h.uv)))
        if (wet) out.push({ icon: "\u{F054A}", text: "Umbrella: " + (wet.now ? "raining now"
            : wet.chance + "% rain " + (wet.hour === hours[0]?.hour ? "soon" : "from " + hourLabel(wet.hour))) })
        if (snow >= 40) out.push({ icon: "\u{F0717}", text: "Boots: " + snow + "% snow" })
        if (wind >= 40) out.push({ icon: "\u{F059D}", text: "Windproof: gusts to " + (imperial ? Math.round(wind * 0.621) + " mph" : wind + " km/h") })
        if (uv >= 6) out.push({ icon: "\u{F04E0}", text: "Sunglasses: UV " + uv })
        if (coldest.hour >= 0 && toC(Number(now.feels)) - toC(coldest.feels) >= 6)
            out.push({ icon: "\u{F0328}", text: "A layer for later" })
        return out
    }

    function minutes(t) {        // "07:05 AM" → minutes after midnight
        const m = /(\d+):(\d+)\s*(AM|PM)/i.exec(t || "")
        return m ? (Number(m[1]) % 12 + (m[3].toUpperCase() === "PM" ? 12 : 0)) * 60 + Number(m[2]) : -1
    }
    // Short, as the schedule's hour ticks: "3p", "12a" (or "15", "00" on a 24-hour clock)
    function hourLabel(h) { return Config.clock24 ? String(h).padStart(2, "0") + ":00" : (h % 12 || 12) + (h < 12 ? "a" : "p") }

    Process {
        id: fetch
        command: ["curl", "-sf", "--max-time", "20", "https://wttr.in/?format=j1"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text)
                    const cur = d.current_condition[0], astro = d.weather[0].astronomy[0]
                    const rise = wear.minutes(astro.sunrise), set = wear.minutes(astro.sunset)
                    const isNight = mins => rise >= 0 && set >= 0 && (mins < rise || mins >= set)
                    const t = new Date(), nowM = t.getHours() * 60 + t.getMinutes()
                    wear.now = { temp: cur["temp_" + wear.unit], feels: cur["FeelsLike" + wear.unit],
                                 desc: cur.weatherDesc[0].value.trim(), wind: cur.windspeedKmph, night: isNight(nowM),
                                 // Rain, drizzle or showers now (wttr.in's codes), or any falling
                                 raining: Number(cur.precipMM) > 0 || [176, 263, 266, 281, 284, 293, 296, 299, 302, 305, 308,
                                          311, 314, 353, 356, 359, 386, 389].includes(Number(cur.weatherCode)) }
                    // The 3-hour slots in the next 9 hours (today, then tomorrow)
                    const out = []
                    d.weather.slice(0, 2).forEach((day, i) => day.hourly.forEach(hr => {
                        const mins = Number(hr.time) / 100 * 60 + i * 1440
                        if (mins > nowM && mins <= nowM + 540)
                            out.push({ hour: Math.floor(mins % 1440 / 60), feels: hr["FeelsLike" + wear.unit],
                                       rain: hr.chanceofrain, snow: hr.chanceofsnow, wind: hr.WindGustKmph,
                                       uv: hr.uvIndex, night: isNight(mins % 1440) })
                    }))
                    wear.hours = out
                    wear.failed = false
                } catch (e) { wear.failed = true }
            }
        }
        onExited: code => { if (code !== 0) wear.failed = true }
    }
    Timer {
        interval: wear.now ? 1800000 : 60000
        running: true; repeat: true; triggeredOnStart: true
        onTriggered: if (!fetch.running) fetch.running = true
    }

    ColumnLayout {
        id: col
        width: parent.width
        visible: wear.outfit !== null
        spacing: 10

        // The suggestion, and why
        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            IconBox { icon: wear.outfit?.icon ?? "" }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Label {
                    Layout.fillWidth: true
                    Layout.rightMargin: 22   // the × on hover
                    text: wear.outfit ? wear.outfit.what + (wear.outfit.more ? ", " + wear.outfit.more : "") : ""
                    font.pixelSize: Theme.fontTitle
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Label {
                    Layout.fillWidth: true
                    text: wear.reason
                    color: Theme.fgDim
                    font.pixelSize: Theme.fontSmall
                    elide: Text.ElideRight
                }
            }
        }

        // What to bring; else just the weather, in a line
        Column {
            Layout.fillWidth: true
            spacing: 4
            Repeater {
                model: wear.extras.slice(0, 2)
                Row {
                    required property var modelData
                    spacing: 8
                    Icon { anchors.verticalCenter: parent.verticalCenter; text: modelData.icon; size: Theme.iconSmall; color: Theme.accentLight }
                    Label { anchors.verticalCenter: parent.verticalCenter; text: modelData.text; color: Theme.fgSoft; font.pixelSize: Theme.fontLabel }
                }
            }
            Label {
                visible: wear.extras.length === 0
                text: wear.now ? wear.now.desc + ", " + wear.now.temp + "°  ·  nothing else to bring" : ""
                color: Theme.fgMuted
                font.pixelSize: Theme.fontLabel
            }
        }
    }
    Label {
        anchors.centerIn: parent
        visible: wear.outfit === null
        text: wear.failed ? "Weather unavailable" : "Loading…"
        color: Theme.fgDim
        font.pixelSize: Theme.fontLabel
    }
}
