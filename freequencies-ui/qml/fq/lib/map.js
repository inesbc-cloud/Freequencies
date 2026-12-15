.pragma library
// Map of venues and nights (ADR 0015). No tiles and no network: venues with coordinates (the
// directory's optional `coords`) are drawn on a plain projection with a rough line of the Tejo, so
// it works offline and on Basecamp (which has no Qt Location). Pure, no Qt.
//   places(venues, occs, venueOf)  -> { placed: [{ id, name, area, lat, lon, nights: [occ] }], unplaced: [...], elsewhere: [occ] }
//   frame(points, w, h, pad)       -> a view; xy(view, lat, lon) -> { x, y }
.import "ext.js" as Ext
.import "weather.js" as Weather

// The Tejo's banks around Lisbon, west to east (rough; for orientation only).
var NORTH_BANK = [[38.6965, -9.4210], [38.6790, -9.3300], [38.6880, -9.2600], [38.6930, -9.2150], [38.6990, -9.1800],
                  [38.7050, -9.1450], [38.7075, -9.1320], [38.7130, -9.1200], [38.7300, -9.1040], [38.7500, -9.0950],
                  [38.7700, -9.0900], [38.7950, -9.0880], [38.8300, -9.0700]]
var SOUTH_BANK = [[38.8300, -9.0200], [38.7600, -9.0300], [38.7000, -9.0500], [38.6650, -9.0750], [38.6600, -9.1000],
                  [38.6800, -9.1400], [38.6880, -9.1550], [38.6850, -9.2000], [38.6650, -9.2500], [38.6400, -9.3000], [38.6300, -9.4200]]

function places(venues, occs, venueOf) {
    var byName = {}, placed = [], unplaced = [], elsewhere = []
    ;(venues || []).forEach(function (v) {
        var name = Ext.str(v.d && v.d.name).trim(); if (!name) return
        var c = Weather.coordsOf(v.d.coords)
        var p = { id: v.id, author: v.author, name: name, area: Ext.str(v.d.area), outdoor: Ext.str(v.d.outdoor), lat: c ? c.lat : null, lon: c ? c.lon : null, nights: [] }
        byName[name.toLowerCase()] = p
        ;(c ? placed : unplaced).push(p)
    })
    ;(occs || []).forEach(function (o) {
        var n = String(venueOf(o) || "").trim().toLowerCase()
        if (n && byName[n]) byName[n].nights.push(o); else elsewhere.push(o)
    })
    function byStart(a, b) { return (a.startTime || 0) - (b.startTime || 0) }
    placed.concat(unplaced).forEach(function (p) { p.nights.sort(byStart) })
    elsewhere.sort(byStart)
    placed.sort(function (a, b) { return a.name.localeCompare(b.name) })
    unplaced.sort(function (a, b) { return (b.nights.length - a.nights.length) || a.name.localeCompare(b.name) })
    return { placed: placed, unplaced: unplaced, elsewhere: elsewhere }
}

// Fit the points (or Lisbon's centre) into w × h with a margin; longitude shrinks by cos(latitude).
// At least ~2.5 km across, so one venue isn't a blur of zoom.
function frame(points, w, h, pad) {
    pad = pad === undefined ? 36 : pad
    var pts = (points || []).filter(function (p) { return typeof p.lat === "number" && typeof p.lon === "number" })
    if (!pts.length) pts = [Weather.LISBON]
    var minLat = 90, maxLat = -90, minLon = 180, maxLon = -180
    pts.forEach(function (p) { minLat = Math.min(minLat, p.lat); maxLat = Math.max(maxLat, p.lat); minLon = Math.min(minLon, p.lon); maxLon = Math.max(maxLon, p.lon) })
    var cLat = (minLat + maxLat) / 2, cLon = (minLon + maxLon) / 2, k = Math.cos(cLat * Math.PI / 180)
    var spanX = Math.max((maxLon - minLon) * k, 0.025), spanY = Math.max(maxLat - minLat, 0.025)
    var s = Math.min((Math.max(1, w - 2 * pad)) / spanX, (Math.max(1, h - 2 * pad)) / spanY)
    return { cLat: cLat, cLon: cLon, k: k, s: s, w: w, h: h }
}
function xy(v, lat, lon) { return { x: v.w / 2 + (lon - v.cLon) * v.k * v.s, y: v.h / 2 - (lat - v.cLat) * v.s } }
function path(v, pts) { return pts.map(function (p) { return xy(v, p[0], p[1]) }) }
// Distance in km (for "near here").
function km(a, b) {
    var R = 6371, dLat = (b.lat - a.lat) * Math.PI / 180, dLon = (b.lon - a.lon) * Math.PI / 180
    var x = Math.sin(dLat / 2) * Math.sin(dLat / 2) + Math.cos(a.lat * Math.PI / 180) * Math.cos(b.lat * Math.PI / 180) * Math.sin(dLon / 2) * Math.sin(dLon / 2)
    return 2 * R * Math.atan2(Math.sqrt(x), Math.sqrt(1 - x))
}
// Which pins get a name next to them: busiest first, skipping any whose label would sit on top of
// one already placed (labels run ~`lw` px to the right of the pin, `lh` px tall).
function labelled(v, placed, lw, lh) {
    lw = lw || 110; lh = lh || 16
    var done = [], out = {}
    ;(placed || []).slice().sort(function (a, b) { return (b.nights.length - a.nights.length) || a.name.localeCompare(b.name) }).forEach(function (p) {
        var q = xy(v, p.lat, p.lon)
        if (done.some(function (d) { return Math.abs(d.y - q.y) < lh && q.x < d.x + lw && d.x < q.x + lw })) return
        done.push(q); out[p.id] = true
    })
    return out
}
function osm(lat, lon) { return "https://www.openstreetmap.org/?mlat=" + lat.toFixed(5) + "&mlon=" + lon.toFixed(5) + "#map=17/" + lat.toFixed(5) + "/" + lon.toFixed(5) }
