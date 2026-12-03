.pragma library
// Weather for a night: Open-Meteo's hourly forecast (next 16 days), fetched by the freequencies_core
// module (views have no network) and kept on this computer, never in Scala. Pure, no Qt.
//   parse(body)            -> { at, hours: [{ t, temp, pop, rain, wind, code }] } or null
//   forWindow(wx, s, e)    -> a summary of the hours a night covers (or null if not in the forecast)
//   warnings(sum)          -> plain-English heads-ups for an outdoor night
//   coordsOf(text)         -> { lat, lon } from "38.7139, -9.1334" (or null)
.import "ext.js" as Ext

var LISBON = { lat: 38.7223, lon: -9.1393 }
var HORIZON_DAYS = 16
var MAX_AGE_MS = 3 * 3600000          // refetch a place's forecast after 3 hours

function coordsOf(text) {
    var m = /^\s*(-?\d{1,2}(?:\.\d+)?)\s*[,;\s]\s*(-?\d{1,3}(?:\.\d+)?)\s*$/.exec(String(text || ""))
    if (!m) return null
    var lat = Number(m[1]), lon = Number(m[2])
    if (!isFinite(lat) || !isFinite(lon) || Math.abs(lat) > 90 || Math.abs(lon) > 180) return null
    return { lat: lat, lon: lon }
}
function placeKey(c) { return c.lat.toFixed(2) + "," + c.lon.toFixed(2) }
// Open-Meteo gives local wall times ("2026-12-05T21:00") plus utc_offset_seconds.
function parse(body, now) {
    var o; try { o = typeof body === "string" ? JSON.parse(body) : body } catch (e) { return null }
    if (!o || typeof o !== "object" || !o.hourly || !Array.isArray(o.hourly.time)) return null
    var h = o.hourly, off = typeof o.utc_offset_seconds === "number" ? o.utc_offset_seconds : 0, hours = []
    function at(arr, i) { return Array.isArray(arr) && typeof arr[i] === "number" && isFinite(arr[i]) ? arr[i] : null }
    for (var i = 0; i < h.time.length; i++) {
        var m = /^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2})$/.exec(Ext.str(h.time[i])); if (!m) continue
        hours.push({ t: Date.UTC(+m[1], +m[2] - 1, +m[3], +m[4], +m[5]) - off * 1000,
                     temp: at(h.temperature_2m, i), pop: at(h.precipitation_probability, i), rain: at(h.precipitation, i),
                     wind: at(h.wind_speed_10m, i), code: at(h.weather_code, i) })
    }
    return hours.length ? { at: now || Date.now(), hours: hours } : null
}
// WMO weather codes, roughly worst-first when picking a night's "headline".
function kindOf(code) {
    if (code === null || code === undefined) return { k: "unknown", icon: "·", label: "No data", rank: -1 }
    if (code >= 95) return { k: "storm", icon: "⛈", label: "Thunderstorms", rank: 7 }
    if ((code >= 71 && code <= 77) || code === 85 || code === 86) return { k: "snow", icon: "❄", label: "Snow", rank: 6 }
    if ((code >= 61 && code <= 67) || (code >= 80 && code <= 82)) return { k: "rain", icon: "🌧", label: "Rain", rank: 5 }
    if (code >= 51 && code <= 57) return { k: "drizzle", icon: "🌦", label: "Drizzle", rank: 4 }
    if (code === 45 || code === 48) return { k: "fog", icon: "🌫", label: "Fog", rank: 3 }
    if (code === 3) return { k: "cloud", icon: "☁", label: "Cloudy", rank: 2 }
    if (code === 1 || code === 2) return { k: "part", icon: "⛅", label: "Partly cloudy", rank: 1 }
    return { k: "clear", icon: "☀", label: "Clear", rank: 0 }
}
// The hours from the start of the night's first hour to its end (at most 24 h, at least 1 h).
function forWindow(wx, start, end) {
    if (!wx || !Array.isArray(wx.hours) || !wx.hours.length) return null
    var s = Math.floor(start / 3600000) * 3600000, e = Math.max(s + 3600000, Math.min(end || start, s + 24 * 3600000))
    var hs = wx.hours.filter(function (h) { return h.t >= s && h.t < e })
    if (!hs.length) return null
    var temps = hs.map(function (h) { return h.temp }).filter(function (x) { return x !== null })
    var pops = hs.map(function (h) { return h.pop }).filter(function (x) { return x !== null })
    var winds = hs.map(function (h) { return h.wind }).filter(function (x) { return x !== null })
    var rain = hs.reduce(function (a, h) { return a + (h.rain || 0) }, 0)
    var worst = hs.map(function (h) { return kindOf(h.code) }).sort(function (a, b) { return b.rank - a.rank })[0]
    return { hours: hs.length, from: hs[0].t,
             tMin: temps.length ? Math.round(Math.min.apply(null, temps)) : null, tMax: temps.length ? Math.round(Math.max.apply(null, temps)) : null,
             pop: pops.length ? Math.max.apply(null, pops) : null, rain: Math.round(rain * 10) / 10,
             wind: winds.length ? Math.round(Math.max.apply(null, winds)) : null, kind: worst,
             hourly: hs.map(function (h) { return { t: h.t, temp: h.temp === null ? null : Math.round(h.temp), pop: h.pop, icon: kindOf(h.code).icon } }) }
}
// Heads-ups for any night (queues, load-in, turnout); the panel makes them louder for outdoor nights. Thresholds: rain chance 50%+, 2 mm+, wind 40 km/h+, 35°C+, 5°C or less.
function warnings(sum) {
    if (!sum) return []
    var out = []
    if (sum.kind && sum.kind.k === "storm") out.push({ k: "storm", text: "Thunderstorms forecast" })
    if ((sum.pop !== null && sum.pop >= 50) || sum.rain >= 2) out.push({ k: "rain", text: "Rain likely", arg: (sum.pop !== null ? sum.pop + "%" : "") + (sum.rain ? (sum.pop !== null ? ", " : "") + sum.rain + " mm" : "") })
    if (sum.wind !== null && sum.wind >= 40) out.push({ k: "wind", text: "Strong wind", arg: sum.wind + " km/h" })
    if (sum.tMax !== null && sum.tMax >= 35) out.push({ k: "heat", text: "Very hot", arg: sum.tMax + "°C" })
    if (sum.tMin !== null && sum.tMin <= 5) out.push({ k: "cold", text: "Cold", arg: sum.tMin + "°C" })
    return out
}
// Is the night in the forecast range (not over, starts within 16 days)?
function inRange(start, end, now) { return (end || start) > now && start < now + HORIZON_DAYS * 86400000 }
// Is a night outdoors? Tagged "outdoor" (or "open air"), or its venue's directory entry says so.
function isOutdoor(tags, venueEntry) {
    var t = (tags || []).map(function (x) { return String(x).toLowerCase() })
    if (t.indexOf("outdoor") >= 0 || t.indexOf("open air") >= 0 || t.indexOf("open-air") >= 0) return true
    return !!(venueEntry && venueEntry.d && (venueEntry.d.outdoor === "Yes" || venueEntry.d.outdoor === "Partly"))
}
// A day at a glance for the calendar grid: 08:00 to midnight local (the hours events happen).
function dayOf(wx, dayStart) {
    var d = new Date(dayStart); d.setHours(0, 0, 0, 0)
    var a = new Date(d.getFullYear(), d.getMonth(), d.getDate(), 8).getTime(), b = new Date(d.getFullYear(), d.getMonth(), d.getDate() + 1).getTime()
    var s = forWindow(wx, a, b)
    return s ? { icon: s.kind.icon, label: s.kind.label, tMin: s.tMin, tMax: s.tMax, pop: s.pop, wet: (s.pop !== null && s.pop >= 50) || s.rain >= 2 } : null
}
