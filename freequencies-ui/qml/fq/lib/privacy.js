.pragma library
// Privacy (ADR 0021): what this computer asks the internet for, kept on this computer only.
// Everything Freequencies syncs goes through Scala/Loam, sealed with each calendar's key. These
// switches cover the few things that reach other websites directly: web images, weather, the Luma
// listings and what desktop notifications show on a locked screen. Pure, no Qt.

// Defaults lean private: what's on by default is what a collective expects to work out of the box.
var DEFAULTS = { webImages: false, weather: true, listings: true, notifyDetails: false }
var SWITCHES = [
    { k: "webImages", l: "Load pictures from other websites by themselves",
      d: "Off: a poster linked from another website only loads when you click it. Loading it tells that website your internet address and when you looked." },
    { k: "weather", l: "Weather forecasts",
      d: "Asks Open-Meteo for the forecast near each venue, rounded to about 1 km. They see your internet address, never the event, its name or who's going." },
    { k: "listings", l: "Update the Luma listings every hour",
      d: "Off: Lisboa's public listings only update when you press update now." },
    { k: "notifyDetails", l: "Show details in desktop notifications",
      d: "Off: notifications only say there's something new, so nothing private shows on a locked or shared screen." }
]

function prefs(saved) {
    var p = {}, s = {}
    try { s = typeof saved === "string" ? (saved ? JSON.parse(saved) : {}) : (saved || {}) } catch (e) { s = {} }
    if (!s || typeof s !== "object") s = {}
    for (var k in DEFAULTS) p[k] = typeof s[k] === "boolean" ? s[k] : DEFAULTS[k]
    return p
}

// About 1.1 km: enough for a forecast, not enough to pin a door (some venues aren't public).
function coarse(c) {
    var r = function (x) { return Math.round(Number(x) * 100) / 100 }
    return { lat: r(c.lat), lon: r(c.lon) }
}

function isWeb(u) { return /^https?:\/\//i.test(String(u || "")) }
function hostOf(u) {
    var m = /^https?:\/\/(?:[^@\/?#]*@)?([^\/?#:]+)/i.exec(String(u || ""))
    return m ? m[1].toLowerCase() : ""
}

// A picture from a link: shown when web images are on, or once the person clicked "show" for it.
// Pictures from this computer (file://) and from Logos Storage never touch another website.
function imageAllowed(u, p, shown) {
    if (!isWeb(u)) return true
    if (p && p.webImages) return true
    return !!(shown && shown[String(u)])
}

// What a desktop notification says. Without details: no names, no text from anyone.
function notifyText(p, title, body, kind) {
    if (p && p.notifyDetails) return [title, body]
    return ["Freequencies", kind === "soon" ? "An event starts soon." : kind === "more" ? body : "Something new: open ALERTS."]
}
