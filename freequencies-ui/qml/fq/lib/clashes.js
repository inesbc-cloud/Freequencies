.pragma library
// Night clashes (#25), across all Freequencies calendars (Scala's own check covers one calendar):
// the same venue booked twice at overlapping times, and the same artist or named crew member on two
// nights that overlap or start the same day. Cancelled nights and cancelled bookings never clash.
.import "nights.js" as Nights
.import "lineup.js" as Lineup
.import "crew.js" as Crew

function occKey(o) { return (o.seriesId || o.id) + "@" + o.occ }
function dayKey(t) { var d = new Date(t); return d.getFullYear() + "-" + d.getMonth() + "-" + d.getDate() }
function overlap(p, q) { return p.startTime < q.endTime && q.startTime < p.endTime }
function live(o) { return Nights.fieldOf(o, "status") !== "Cancelled" }

// occKey -> [{ kind: "venue" | "person", name, other }]
function clashes(occs) {
    var xs = occs.filter(live), out = {}
    function add(a, b, kind, name) { var k = occKey(a); (out[k] = out[k] || []).push({ kind: kind, name: name, other: b }) }
    for (var a = 0; a < xs.length; a++) for (var b = a + 1; b < xs.length; b++) {
        var p = xs[a], q = xs[b]
        if (occKey(p) === occKey(q)) continue
        var v = Nights.fieldOf(p, "venue").trim().toLowerCase()
        if (v && v === Nights.fieldOf(q, "venue").trim().toLowerCase() && overlap(p, q)) { add(p, q, "venue", Nights.fieldOf(p, "venue").trim()); add(q, p, "venue", Nights.fieldOf(q, "venue").trim()) }
        if (!overlap(p, q) && dayKey(p.startTime) !== dayKey(q.startTime)) continue
        var pp = people(p), qq = people(q)
        for (var key in pp) if (qq[key]) { add(p, q, "person", pp[key]); add(q, p, "person", qq[key]) }
    }
    return out
}
// Booked artists and named crew of a night: key -> name.
function people(o) {
    var out = {}, lu = Lineup.lineupOf(o).concat(Crew.crewOf(o).filter(function (c) { return !!c.name }))
    for (var i = 0; i < lu.length; i++) if (lu[i].status !== "cancelled") out[Lineup.artistKey(lu[i])] = lu[i].name
    return out
}
// Softer than a clash (not counted in the ⚠ marks): the same artist or named crew member on another
// night in the same Monday–Sunday week (not already a clash), and anyone on 3+ nights in one month.
// occKey -> [{ kind: "week", name, other } | { kind: "month", name, count }]
function weekKey(t) { var d = new Date(t); d.setHours(0, 0, 0, 0); d.setDate(d.getDate() - ((d.getDay() + 6) % 7)); return d.getTime() }
function monthKey(t) { var d = new Date(t); return d.getFullYear() + "-" + d.getMonth() }
function busy(occs, monthMax) {
    var xs = occs.filter(live), out = {}, max = monthMax || 3
    function add(o, x) { var k = occKey(o); (out[k] = out[k] || []).push(x) }
    var ppl = xs.map(people)
    for (var a = 0; a < xs.length; a++) for (var b = a + 1; b < xs.length; b++) {
        var p = xs[a], q = xs[b]
        if (occKey(p) === occKey(q) || weekKey(p.startTime) !== weekKey(q.startTime)) continue
        if (overlap(p, q) || dayKey(p.startTime) === dayKey(q.startTime)) continue   // already a clash
        for (var key in ppl[a]) if (ppl[b][key]) { add(p, { kind: "week", name: ppl[a][key], other: q }); add(q, { kind: "week", name: ppl[b][key], other: p }) }
    }
    var months = {}   // month -> person key -> [index]
    for (var i = 0; i < xs.length; i++) {
        var mk = monthKey(xs[i].startTime), m = months[mk] = months[mk] || {}
        for (var k2 in ppl[i]) (m[k2] = m[k2] || []).push(i)
    }
    for (var mk2 in months) for (var k3 in months[mk2]) {
        var idx = months[mk2][k3]; if (idx.length < max) continue
        idx.forEach(function (j) { add(xs[j], { kind: "month", name: ppl[j][k3], count: idx.length }) })
    }
    return out
}
function busyLine(c, when) {
    return c.kind === "month" ? c.name + " is on " + c.count + " nights this month"
                              : c.name + " is also on " + (c.other.title || "another event") + " the same week, " + when
}
function line(c, when) {
    return c.kind === "venue" ? "⚠ " + c.name + " is also booked for " + (c.other.title || "another event") + ", " + when
                              : "⚠ " + c.name + " is also on " + (c.other.title || "another event") + ", " + when
}
