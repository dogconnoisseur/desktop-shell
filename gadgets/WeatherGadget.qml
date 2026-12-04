import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.config
import qs.components

// Current weather, today's high/low and the next few hours, from wttr.in (no account;
// it locates you by your connection unless Config.weatherLocation is set).
// Refreshes every 30 minutes; °F or °C follows your locale.
Gadget {
    id: w
    key: "weather"
    w: 236
    h: 150

    readonly property bool imperial: Qt.locale().measurementSystem !== Locale.MetricSystem
    readonly property string unit: imperial ? "F" : "C"
    property var now: null        // { temp, feels, desc, code, place, hi, lo, night }
    property var next: []         // [{ label, temp, code, night }]
    property string error: ""

    function glyph(code, night) {
        const c = Number(code)
        if (c === 113) return night ? "\u{F0594}" : "\u{F0599}"                   // clear
        if (c === 116) return night ? "\u{F0F31}" : "\u{F0595}"                   // partly cloudy
        if (c === 119 || c === 122) return "\u{F0590}"                              // cloudy
        if ([143, 248, 260].includes(c)) return "\u{F0591}"                         // fog
        if ([200, 386, 389, 392, 395].includes(c)) return "\u{F0593}"               // thunder
        if ([179, 182, 185, 227, 230, 317, 320, 323, 326, 329, 332, 335, 338, 350, 362, 365, 368, 371, 374, 377].includes(c))
            return "\u{F0598}"                                                      // snow, sleet
        if ([305, 308, 356, 359].includes(c)) return "\u{F0596}"                    // heavy rain
        return "\u{F0597}"                                                          // rain, drizzle
    }
    function minutes(t) {        // "07:05 AM" -> minutes after midnight
        const m = /(\d+):(\d+)\s*(AM|PM)/i.exec(t || "")
        return m ? (Number(m[1]) % 12 + (m[3].toUpperCase() === "PM" ? 12 : 0)) * 60 + Number(m[2]) : -1
    }

    Process {
        id: fetch
        command: ["curl", "-sf", "--max-time", "20",
                  "https://wttr.in/" + encodeURIComponent(Config.weatherLocation) + "?format=j1"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text)
                    const cur = d.current_condition[0], today = d.weather[0]
                    const astro = today.astronomy[0]
                    const rise = w.minutes(astro.sunrise), set = w.minutes(astro.sunset)
                    const isNight = mins => rise >= 0 && set >= 0 && (mins < rise || mins >= set)
                    const nowD = new Date(), nowM = nowD.getHours() * 60 + nowD.getMinutes()
                    const area = d.nearest_area?.[0]
                    w.now = {
                        temp: cur["temp_" + w.unit], feels: cur["FeelsLike" + w.unit],
                        desc: cur.weatherDesc[0].value.trim(), code: cur.weatherCode,
                        place: Config.weatherLocation || area?.areaName?.[0]?.value || "",
                        hi: today["maxtemp" + w.unit], lo: today["mintemp" + w.unit], night: isNight(nowM)
                    }
                    // Next three 3-hour slots after now (today, then tomorrow)
                    const slots = []
                    d.weather.slice(0, 2).forEach((day, i) => day.hourly.forEach(hr => {
                        const mins = Number(hr.time) / 100 * 60 + i * 1440
                        if (mins > nowM) slots.push({ mins, temp: hr["temp" + w.unit], code: hr.weatherCode })
                    }))
                    w.next = slots.slice(0, 3).map(s => {
                        const hr = Math.floor(s.mins % 1440 / 60)
                        return { label: (hr % 12 || 12) + (hr < 12 ? " AM" : " PM"), temp: s.temp, code: s.code,
                                 night: isNight(s.mins % 1440) }
                    })
                    w.error = ""
                } catch (e) {
                    w.error = "Weather unavailable"
                }
            }
        }
        onExited: code => { if (code !== 0) w.error = "Weather unavailable" }
    }
    Timer {
        interval: w.now ? 1800000 : 60000         // retry each minute until the first success
        running: true; repeat: true; triggeredOnStart: true
        onTriggered: if (!fetch.running) fetch.running = true
    }

    Glass { anchors.fill: parent }

    component Shadowed: Text {
        color: "#3b2f73"
        font.family: Theme.font
        style: Text.Raised
        styleColor: Qt.rgba(1, 1, 1, 0.6)
    }

    Shadowed {
        anchors.centerIn: parent
        visible: !w.now
        text: w.error || "Loading weather…"
        font.pixelSize: Theme.fontSizeSmall + 1
    }

    ColumnLayout {
        visible: !!w.now
        anchors { fill: parent; leftMargin: 16; rightMargin: 14; topMargin: 12; bottomMargin: 11 }
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Shadowed {
                text: w.now ? w.glyph(w.now.code, w.now.night) : ""
                font.pixelSize: 40
            }
            Shadowed {
                text: w.now ? w.now.temp + "°" : ""
                font.pixelSize: 34
                font.weight: Font.DemiBold
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Shadowed { Layout.fillWidth: true; text: w.now?.desc ?? ""; font.pixelSize: Theme.fontSizeSmall + 2; font.weight: Font.DemiBold; elide: Text.ElideRight }
                Shadowed { Layout.fillWidth: true; text: w.now?.place ?? ""; color: "#6a5ca6"; font.pixelSize: Theme.fontSizeSmall; elide: Text.ElideRight }
                Shadowed {
                    text: w.now ? "H " + w.now.hi + "°  L " + w.now.lo + "°" : ""
                    color: "#6a5ca6"
                    font.pixelSize: Theme.fontSizeSmall
                }
            }
        }

        // Thin divider, then the next hours
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Qt.rgba(0.23, 0.18, 0.45, 0.18) }
        RowLayout {
            Layout.fillWidth: true
            spacing: 0
            Repeater {
                model: w.next
                RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 4
                    Item { Layout.fillWidth: true }
                    Shadowed { text: modelData.label; color: "#6a5ca6"; font.pixelSize: Theme.fontSizeSmall - 1 }
                    Shadowed { text: w.glyph(modelData.code, modelData.night); font.pixelSize: 15 }
                    Shadowed { text: modelData.temp + "°"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.DemiBold }
                    Item { Layout.fillWidth: true }
                }
            }
        }
    }
}
