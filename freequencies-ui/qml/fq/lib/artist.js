.pragma library
// Artist kit (ADR 0024): what an artist needs beside the promo images.
//   EPK        — a one-sheet to send promoters: bio, sounds, links, rider, fee, contact.
//   My month   — every day of a month: shows (with the fee), free days (with the fee you ask),
//                busy days; totals of what's confirmed and what's still being talked about.
//   Recibos verdes — a reminder per paid show to issue the recibo verde, with the IRS withholding.
// Everything here is kept on this computer (Settings), never shared, except what the artist copies
// or saves. Shows also come from events with the artist on the line-up (fee from the booking).
// Pure functions, no Qt.
.import "ext.js" as Ext

var DAY = 86400000
var EPK_KEYS = ["name", "pronouns", "based", "genres", "bio", "bioPt", "listen", "links", "rider", "fee", "contact", "press"]
var EPK_NEED = ["name", "bio", "listen", "contact"]

// Start from the artist's own Artist pool entry (ADR 0015) where the EPK field is still empty.
function epkFromPool(epk, d) {
    var out = {}; EPK_KEYS.forEach(function (k) { out[k] = Ext.str(epk && epk[k]) })
    if (!d) return out
    var map = { name: "name", pronouns: "pronouns", based: "based", genres: "genres", listen: "links", contact: "contact", fee: "fee" }
    for (var k in map) if (!out[k].trim() && Ext.str(d[map[k]]).trim()) out[k] = Ext.str(d[map[k]]).trim()
    return out
}
function epkMissing(epk) { return EPK_NEED.filter(function (k) { return !Ext.str(epk && epk[k]).trim() }) }

var EPK_WORDS = {
    en: { based: "Based in", sounds: "Sounds", listen: "Listen", links: "Links", rider: "Tech rider", fee: "Fee", contact: "Bookings", press: "Press" },
    pt: { based: "Base", sounds: "Sonoridades", listen: "Ouvir", links: "Links", rider: "Rider técnico", fee: "Cachet", contact: "Marcações", press: "Imprensa" }
}
// The EPK as plain text, to paste in an email or a DM. Bio in the chosen language when there is one.
function epkText(epk, lang) {
    var w = EPK_WORDS[lang] || EPK_WORDS.en, e = epk || {}
    var s = function (k) { return Ext.str(e[k]).trim() }
    var head = s("name") + (s("pronouns") ? " (" + s("pronouns") + ")" : "")
    var bio = lang === "pt" ? (s("bioPt") || s("bio")) : (s("bio") || s("bioPt"))
    var lines = [head]
    if (bio) { lines.push(""); lines.push(bio) }
    lines.push("")
    ;[["based", w.based], ["genres", w.sounds], ["listen", w.listen], ["links", w.links], ["press", w.press], ["rider", w.rider], ["fee", w.fee], ["contact", w.contact]]
        .forEach(function (p) { if (s(p[0])) lines.push(p[1] + ": " + s(p[0])) })
    return lines.join("\n").replace(/\n{3,}/g, "\n\n").trim()
}

// ── My month ──
function pad(n) { return (n < 10 ? "0" : "") + n }
function dayKey(ms) { var d = new Date(ms); return d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate()) }
function keyTime(k) { var m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(Ext.str(k)); return m ? new Date(+m[1], +m[2] - 1, +m[3]).getTime() : null }
function num(v) { var x = Number(String(v === undefined || v === null ? "" : v).replace(",", ".").replace(/[^\d.]/g, "")); return isFinite(x) && String(v).trim() !== "" ? x : null }
// A show from the calendar (a booking) or typed by hand: {id, start, title, venue, fee, currency, status, own}
// status: "confirmed" | "asked" (being talked about) | "cancelled" (left out)
function cleanGig(g) {
    var st = g && g.status === "confirmed" ? "confirmed" : g && g.status === "cancelled" ? "cancelled" : "asked"
    return { id: Ext.str(g && g.id), start: g && typeof g.start === "number" ? g.start : null, title: Ext.str(g && g.title), venue: Ext.str(g && g.venue),
             fee: num(g && g.fee), currency: Ext.str(g && g.currency) || "EUR", status: st, own: !!(g && g.own) }
}
// month(2027, 0, gigs, marks, now) — mon is 0-based. marks: { "2027-01-12": { s: "free"|"busy", fee: "200" } }
// Returns { first, days: [{ key, d, dow, gigs, mark, fee, past }], confirmed, asked, shows, free, lead }
// lead = empty cells before day 1 in a Monday-first grid.
function month(year, mon, gigs, marks, now) {
    var first = new Date(year, mon, 1), n = new Date(year, mon + 1, 0).getDate(), today = dayKey(typeof now === "number" ? now : Date.now())
    var by = {}, out = { first: first.getTime(), days: [], confirmed: 0, asked: 0, shows: 0, free: 0, lead: (first.getDay() + 6) % 7 }
    ;(gigs || []).map(cleanGig).forEach(function (g) {
        if (g.start === null || g.status === "cancelled") return
        var d = new Date(g.start); if (d.getFullYear() !== year || d.getMonth() !== mon) return
        ;(by[dayKey(g.start)] = by[dayKey(g.start)] || []).push(g)
    })
    for (var i = 1; i <= n; i++) {
        var key = year + "-" + pad(mon + 1) + "-" + pad(i), gs = (by[key] || []).sort(function (a, b) { return a.start - b.start })
        var mk = marks && marks[key], mark = gs.length ? "show" : (mk && (mk.s === "free" || mk.s === "busy") ? mk.s : "")
        var past = key < today
        gs.forEach(function (g) { out.shows++; if (g.fee !== null) { if (g.status === "confirmed") out.confirmed += g.fee; else out.asked += g.fee } })
        if (mark === "free" && !past) out.free++
        out.days.push({ key: key, d: i, dow: (new Date(year, mon, i).getDay() + 6) % 7, gigs: gs, mark: mark, fee: mark === "free" && mk ? Ext.str(mk.fee) : "", past: past })
    }
    out.confirmed = Math.round(out.confirmed * 100) / 100; out.asked = Math.round(out.asked * 100) / 100
    return out
}
// The free days still ahead, as "28/01" lines (with the fee you ask), for the Bookings open image.
function freeLines(m) {
    return (m && m.days || []).filter(function (x) { return x.mark === "free" && !x.past }).map(function (x) {
        var p = x.key.split("-"); return p[2] + "/" + p[1] + (x.fee ? " " + x.fee : "") })
}
function setMark(marks, key, s, fee) {
    var o = {}; for (var k in (marks || {})) o[k] = marks[k]
    if (!s) delete o[key]; else o[key] = s === "free" && Ext.str(fee).trim() ? { s: s, fee: Ext.str(fee).trim() } : { s: s }
    return o
}

// ── Recibos verdes ──
// One per paid, confirmed show that has happened (or is today). Due: issue it when you're paid; we
// remind from the day after the show and call it late after 5 working days (≈ 7 days).
// wht: IRS withholding % (23 in Portugal, 25 for artists based abroad, 0 if exempt or the payer
// has no organised accounting). Not tax advice.
function rvCalc(fee, wht) {
    var f = num(fee) || 0, w = num(wht); if (w === null) w = 23
    var withheld = Math.round(f * w) / 100
    return { gross: f, wht: w, withheld: withheld, net: Math.round((f - withheld) * 100) / 100 }
}
function receipts(gigs, done, now, wht) {
    var t = typeof now === "number" ? now : Date.now()
    return (gigs || []).map(cleanGig).filter(function (g) { return g.status === "confirmed" && g.fee !== null && g.fee > 0 && g.start !== null && g.start <= t })
        .map(function (g) {
            var key = g.id || dayKey(g.start) + ":" + g.title, isDone = !!(done && done[key])
            var due = keyTime(dayKey(g.start + DAY))
            return { key: key, gig: g, done: isDone, due: due, late: !isDone && t > due + 7 * DAY, calc: rvCalc(g.fee, wht) }
        }).sort(function (a, b) { return (a.done - b.done) || (b.gig.start - a.gig.start) })
}
function todoCount(list) { return (list || []).filter(function (r) { return !r.done }).length }
