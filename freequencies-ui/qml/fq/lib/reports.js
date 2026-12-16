.pragma library
// Reports: numbers with a clear owner and a clear question.
//   eventResult(ev)        — how did this event go? (money, audience, break-even, plan vs actual)
//   yearReport(evs, …)     — how is this collective doing? (+ the numbers funders ask for)
//   cityPulse(evs, …)      — what's on in Lisbon? (busy and empty weekends, crowded nights)
// Pure, no Qt. Text shown to people goes through `tr` (Fq.t) when given.
.import "ext.js" as Ext
.import "nights.js" as Nights
.import "lineup.js" as Lineup
.import "money.js" as Money
.import "tickets.js" as Tickets
.import "venues.js" as Venues
.import "details.js" as Details
.import "crew.js" as Crew

var DAY = 86400000
function id(s, a) { var o = s; (a || []).forEach(function (v, i) { o = o.split("%" + (i + 1)).join(String(v)) }); return o }
// "150–300" → 225 (the middle of an expected-audience band); "600+" → 600; "Under 50" → 40.
function expectedOf(band) {
    var s = Ext.str(band), m = /(\d+)\s*[–-]\s*(\d+)/.exec(s)
    if (m) return Math.round((+m[1] + +m[2]) / 2)
    m = /(\d+)\+/.exec(s); if (m) return +m[1]
    m = /(\d+)/.exec(s); if (m) return Math.round(+m[1] * 0.8)
    return 0
}

function eventResult(ev) {
    var m = Money.moneyOf(ev), t = Tickets.ticketsOf(ev) || {}, det = Details.detailsOf(ev)
    var att = Venues.attendanceOf(ev), cap = Ext.num(t.capacity) || 0, price = Ext.num(t.price)
    var lu = Lineup.lineupOf(ev).filter(function (b) { return b.status !== "cancelled" })
    var paid = lu.filter(function (b) { return b.fee !== null && b.fee > 0 }).length
    var other = m.inc, costs = m.costs
    var be = price && price > 0 ? Math.max(0, Math.ceil((costs - other) / price)) : null
    var exp = expectedOf(det.audience)
    return { cur: m.cur, income: m.income, costs: costs, profit: m.profit, tickets: m.tickets, fees: m.fees,
             attendance: att, capacity: cap, fill: cap > 0 ? Math.min(1, att / cap) : null,
             costPerHead: att > 0 ? costs / att : null, breakEven: be, artists: lu.length, artistsPaid: paid,
             expected: exp, vsExpected: exp > 0 && att > 0 ? att / exp : null,
             hasMoney: m.income > 0 || costs > 0, hasAudience: att > 0 }
}

// evs: the collective's events (masters, one per occurrence for series) in [from, to).
function yearReport(evs, from, to) {
    var r = { events: 0, cancelled: 0, audience: 0, income: 0, costs: 0, profit: 0, cur: "EUR",
              artists: 0, local: 0, wnb: 0, first: 0, emerging: 0, veteran: 0, free: 0, accessible: 0, venues: 0, crew: 0, paidArtists: 0 }
    var seenA = {}, seenV = {}, seenC = {}
    for (var i = 0; i < (evs || []).length; i++) {
        var e = evs[i]
        if (!e || e.startTime < from || e.startTime >= to) continue
        if (Nights.fieldOf(e, "status") === "Cancelled") { r.cancelled++; continue }
        r.events++
        var m = Money.moneyOf(e); r.income += m.income; r.costs += m.costs; r.cur = m.cur
        r.audience += Venues.attendanceOf(e)
        var det = Details.detailsOf(e), t = Tickets.ticketsOf(e) || {}
        if (det.free === true || (Ext.num(t.price) === 0)) r.free++
        if (Ext.str(det.access).trim()) r.accessible++
        var v = Nights.fieldOf(e, "venue").trim().toLowerCase(); if (v && !seenV[v]) { seenV[v] = true; r.venues++ }
        var lu = Lineup.lineupOf(e)
        for (var k = 0; k < lu.length; k++) {
            var b = lu[k]; if (b.status === "cancelled") continue
            var key = Lineup.artistKey(b), d = rawBooking(e, b.id)
            if (!seenA[key]) {
                seenA[key] = true; r.artists++
                if (d.local === true) r.local++
                if (d.wnb === true) r.wnb++
                if (d.first === true) r.first++
                if (d.emerging === true) r.emerging++
                if (d.veteran === true) r.veteran++
            }
            if (b.fee !== null && b.fee > 0) r.paidArtists++
        }
        var cr = Crew.crewOf(e)
        for (var c = 0; c < cr.length; c++) { var nm = Ext.str(cr[c].name).trim().toLowerCase(); if (nm && !seenC[nm]) { seenC[nm] = true; r.crew++ } }
    }
    r.profit = r.income - r.costs
    r.avgAudience = r.events ? Math.round(r.audience / r.events) : 0
    return r
}
function rawBooking(ev, bookingId) {
    var xs = Ext.extOf(ev, "artist")
    for (var i = 0; i < xs.length; i++) if (xs[i].id === bookingId) return Ext.dataOf(xs[i])
    return {}
}
function pct(n, d) { return d > 0 ? Math.round(100 * n / d) + "%" : "—" }

// A short paragraph and table for funding applications (in the app's language via tr).
function applicationText(r, who, period, tr) {
    tr = tr || id
    var lines = [
        tr("%1 organised %2 events in %3, for about %4 people (%5 on average).", [who, r.events, period, r.audience, r.avgAudience]),
        tr("We programmed %1 artists (%2 based in Lisbon, %3 women or non-binary, %4 performing for the first time) and paid %5 artist fees.", [r.artists, r.local, r.wnb, r.first, r.paidArtists]),
        tr("%1 events were free and %2 had accessibility measures; %3 venues and %4 crew members took part.", [r.free, r.accessible, r.venues, r.crew])
    ]
    var table = [
        [tr("Events"), r.events], [tr("Audience"), r.audience], [tr("Artists"), r.artists],
        [tr("Lisbon-based artists"), r.local + " (" + pct(r.local, r.artists) + ")"],
        [tr("Women and non-binary artists"), r.wnb + " (" + pct(r.wnb, r.artists) + ")"],
        [tr("First-time performers"), r.first + " (" + pct(r.first, r.artists) + ")"],
        [tr("Emerging artists (2 years or less)"), r.emerging + " (" + pct(r.emerging, r.artists) + ")"],
        [tr("Veteran artists (10 years or more)"), r.veteran + " (" + pct(r.veteran, r.artists) + ")"],
        [tr("Free events"), r.free], [tr("Events with accessibility measures"), r.accessible], [tr("Venues"), r.venues], [tr("Crew"), r.crew]
    ]
    return lines.join(" ") + "\n\n" + table.map(function (row) { return row[0] + ": " + row[1] }).join("\n")
}

// What's on in the city: the next `weeks` weekends (Fri–Sun) with how many events, and the
// nights with 3+ events (crowded) — from the Lisboa calendar and the public listings.
function cityPulse(evs, now, weeks) {
    var d = new Date(now), dow = d.getDay()
    var fri = new Date(d.getFullYear(), d.getMonth(), d.getDate() + ((5 - dow + 7) % 7), 0, 0, 0).getTime()
    if (dow === 6 || dow === 0) fri -= 7 * DAY   // a weekend in progress counts
    var out = [], byNight = {}
    for (var w = 0; w < weeks; w++) out.push({ start: fri + w * 7 * DAY, end: fri + w * 7 * DAY + 3 * DAY, count: 0, titles: [] })
    for (var i = 0; i < (evs || []).length; i++) {
        var e = evs[i]; if (!e || Nights.fieldOf(e, "status") === "Cancelled") continue
        for (var k = 0; k < out.length; k++) if (e.startTime >= out[k].start && e.startTime < out[k].end) { out[k].count++; if (out[k].titles.length < 4) out[k].titles.push(Ext.str(e.title)) }
        if (e.startTime >= now - DAY && e.startTime < now + weeks * 7 * DAY) {
            var n = new Date(e.startTime - 6 * 3600000); var key = n.getFullYear() + "-" + (n.getMonth() + 1) + "-" + n.getDate()
            ;(byNight[key] = byNight[key] || { day: new Date(n.getFullYear(), n.getMonth(), n.getDate()).getTime(), n: 0 }).n++
        }
    }
    var counts = out.map(function (x) { return x.count })
    var max = Math.max.apply(null, counts.concat([1]))
    var crowded = Object.keys(byNight).map(function (k) { return byNight[k] }).filter(function (x) { return x.n >= 3 }).sort(function (a, b) { return a.day - b.day })
    return { weekends: out, max: max, crowded: crowded, quietest: out.slice().sort(function (a, b) { return a.count - b.count || a.start - b.start })[0] || null }
}

// ── Reports for a Lisbon collective (ADR 0020) ──────────────────────────────────────────────────
// Budget lines carry only a label, so they're sorted by words in it (PT and EN).
var INCOME_KINDS = [
    { k: "Grants and support", re: /apoio|subs[ií]dio|grant|dgartes|egeac|c[aâ]mara|\bcml\b|junta|bolsa|fundo|fund|gda|spa\b|funda[cç][aã]o|mecenato|crowdfund|ppl\b/i },
    { k: "Bar", re: /\bbar\b|bebida|drink|cerveja|beer/i },
    { k: "Sponsors and partners", re: /patroc|sponsor|parceir|partner|co-?pro/i },
    { k: "Donations and merch", re: /dona[cç]|donat|merch|t-?shirt|tote|disco|vinyl|vinil/i }
]
var COST_KINDS = [
    { k: "Venue", re: /sala|venue|espa[cç]o|aluguer|renda|rent|clube|club/i },
    { k: "Sound, lights and gear", re: /\bsom\b|sound|\bpa\b|luz|luzes|light|t[eé]cnic|tech|backline|equipamento|gear|dj ?set ?up/i },
    { k: "Crew and security", re: /seguran|security|staff|crew|equipa|porta|door|bar ?staff|limpeza|cleaning|produ[cç][aã]o/i },
    { k: "Travel and stay", re: /viag|travel|transport|uber|bolt|t[aá]xi|voo|flight|comboio|train|aloj|hotel|airbnb|accommodation|dorm/i },
    { k: "Promo and design", re: /promo|cartaz|poster|print|impress|ads?\b|an[uú]ncio|design|flyer|instagram|meta/i },
    { k: "Licences and rights", re: /licen|spa\b|direitos|rights|igac|seguro|insurance|taxa|fee c[aâ]mara/i },
    { k: "Hospitality", re: /catering|comida|food|jantar|dinner|rider|[aá]gua|water/i }
]
function kindOf(label, kinds) { var s = Ext.str(label); for (var i = 0; i < kinds.length; i++) if (kinds[i].re.test(s)) return kinds[i].k; return "Other" }

// The events a report counts: not cancelled, in [from, to).
function counted(evs, from, to) {
    return (evs || []).filter(function (e) { return e && e.startTime >= from && e.startTime < to && Nights.fieldOf(e, "status") !== "Cancelled" })
}
function sortedRows(m) { return Object.keys(m).map(function (k) { return { k: k, v: m[k] } }).filter(function (x) { return x.v > 0 }).sort(function (a, b) { return b.v - a.v }) }

// Money and audience for a season: where the money came from and went, fill, break-even.
//   capOf(venueName) -> a capacity from the venue directory, when the event has none of its own
function overview(evs, from, to, capOf) {
    var xs = counted(evs, from, to)
    var r = { events: xs.length, audience: 0, income: 0, costs: 0, profit: 0, cur: "EUR", inBy: {}, outBy: {}, fillSum: 0, fillN: 0,
              brokeEven: 0, withMoney: 0, ticketIncome: 0, ticketsSold: 0, months: [] }
    for (var mo = 0; mo < 12; mo++) r.months.push({ m: mo, events: 0, audience: 0 })
    xs.forEach(function (e) {
        var m = Money.moneyOf(e), t = Tickets.ticketsOf(e) || {}, att = Venues.attendanceOf(e)
        r.cur = m.cur; r.income += m.income; r.costs += m.costs; r.audience += att
        if (m.tickets > 0) { r.inBy["Tickets"] = (r.inBy["Tickets"] || 0) + m.tickets; r.ticketIncome += m.tickets; r.ticketsSold += Ext.num(t.sold) || 0 }
        if (m.fees > 0) r.outBy["Artist fees"] = (r.outBy["Artist fees"] || 0) + m.fees
        Money.linesOf(e).forEach(function (l) {
            var a = Ext.num(l.d.amount); if (a === null) return
            if (l.d.dir === "in") { var ki = kindOf(l.d.label, INCOME_KINDS); r.inBy[ki] = (r.inBy[ki] || 0) + a }
            else { var ko = kindOf(l.d.label, COST_KINDS); r.outBy[ko] = (r.outBy[ko] || 0) + a }
        })
        if (m.income > 0 || m.costs > 0) { r.withMoney++; if (m.profit >= 0) r.brokeEven++ }
        var cap = Ext.num(t.capacity) || (capOf ? Ext.num(capOf(Nights.fieldOf(e, "venue"))) : 0) || 0
        if (cap > 0 && att > 0) { r.fillSum += Math.min(1, att / cap); r.fillN++ }
        var mm = new Date(e.startTime).getMonth(); r.months[mm].events++; r.months[mm].audience += att
    })
    r.profit = r.income - r.costs
    r.fill = r.fillN ? r.fillSum / r.fillN : null
    r.costPerHead = r.audience > 0 ? r.costs / r.audience : null
    r.avgTicket = r.ticketsSold > 0 ? r.ticketIncome / r.ticketsSold : null
    r.incomeRows = sortedRows(r.inBy); r.costRows = sortedRows(r.outBy)
    r.grantShare = r.income > 0 ? (r.inBy["Grants and support"] || 0) / r.income : null
    return r
}

// Who was on the bills. Self-description comes only from the artist pool (what artists chose to
// share) and is only ever counted; counts under 3 read as "fewer than 3" so nobody is singled out.
var SMALL = 3
var POOL_GROUPS = ["Woman", "Non-binary", "Trans", "Queer / LGBTQIA+", "Marginalised communities", "Disabled", "Neurodivergent", "Working-class background", "Over 40"]
function foldName(s) {
    var x = Ext.str(s).toLowerCase(); if (x.normalize) x = x.normalize("NFD").replace(/[̀-ͯ]/g, "")
    return x.replace(/[^a-z0-9]+/g, " ").trim()
}
function artists(evs, from, to, poolEntries) {
    var xs = counted(evs, from, to), pool = {}
    ;(poolEntries || []).forEach(function (p) { var k = foldName(p.d && p.d.name); if (k) pool[k] = p.d })
    var seen = {}, r = { artists: 0, bookings: 0, paid: 0, unpaid: 0, fees: 0, cur: "EUR", local: 0, wnb: 0, first: 0, emerging: 0, veteran: 0, inPool: 0, groups: {}, repeat: 0, top: [] }
    var times = {}
    xs.forEach(function (e) {
        Lineup.lineupOf(e).forEach(function (b) {
            if (b.status === "cancelled") return
            r.bookings++
            if (b.fee !== null && b.fee > 0) { r.paid++; r.fees += b.fee; if (b.currency) r.cur = b.currency } else r.unpaid++
            var key = b.contact ? "c:" + b.contact : "n:" + foldName(b.name)
            times[key] = times[key] || { name: b.name, n: 0 }; times[key].n++
            if (seen[key]) return
            seen[key] = true; r.artists++
            if (b.local) r.local++
            if (b.wnb) r.wnb++
            if (b.first) r.first++
            if (b.emerging) r.emerging++
            if (b.veteran) r.veteran++
            var pd = pool[foldName(b.name)]
            if (pd) {
                r.inPool++
                ;(Array.isArray(pd.self) ? pd.self : []).forEach(function (g) { r.groups[g] = (r.groups[g] || 0) + 1 })
            }
        })
    })
    r.avgFee = r.paid ? r.fees / r.paid : null
    var reps = Object.keys(times).map(function (k) { return times[k] }).filter(function (x) { return x.n >= 3 }).sort(function (a, b) { return b.n - a.n || a.name.localeCompare(b.name) })
    r.repeat = reps.length; r.top = reps.slice(0, 5)
    r.groupRows = POOL_GROUPS.filter(function (g) { return r.groups[g] }).map(function (g) { return { k: g, n: r.groups[g], shown: r.groups[g] >= SMALL } })
    return r
}
// "fewer than 3" for small counts (tr for the words)
function safeCount(n, tr) { tr = tr || id; return n >= SMALL ? String(n) : (n > 0 ? tr("fewer than 3") : "0") }

// Per venue: how often, how full, how it went. venueCap(name) -> capacity from the directory.
function venueRows(evs, from, to, venueCap) {
    var by = {}
    counted(evs, from, to).forEach(function (e) {
        var name = Nights.fieldOf(e, "venue").trim(); if (!name) return
        var k = name.toLowerCase(), v = by[k] = by[k] || { name: name, events: 0, audience: 0, result: 0, cur: "EUR", fillSum: 0, fillN: 0 }
        var m = Money.moneyOf(e), t = Tickets.ticketsOf(e) || {}, att = Venues.attendanceOf(e)
        v.events++; v.audience += att; v.result += m.profit; v.cur = m.cur
        var cap = Ext.num(t.capacity) || (venueCap ? Ext.num(venueCap(name)) : 0) || 0
        if (cap > 0 && att > 0) { v.fillSum += Math.min(1, att / cap); v.fillN++ }
    })
    return Object.keys(by).map(function (k) { var v = by[k]; v.fill = v.fillN ? v.fillSum / v.fillN : null; v.avgAudience = v.events ? Math.round(v.audience / v.events) : 0; return v })
        .sort(function (a, b) { return b.events - a.events || b.audience - a.audience || a.name.localeCompare(b.name) })
}

// One row per event, for funders' activity reports (DGArtes, Câmara / EGEAC): CSV, comma separated,
// quoted where needed, header in the app's language.
function csvCell(v) { var s = v === null || v === undefined ? "" : String(v); return /[",\n;]/.test(s) ? '"' + s.replace(/"/g, '""') + '"' : s }
function activityCsv(evs, from, to, tr) {
    tr = tr || id
    var head = [tr("Date"), tr("Event"), tr("Venue"), tr("Type"), tr("Audience"), tr("Capacity"), tr("Free entry"), tr("Accessibility"),
                tr("Artists"), tr("Artist fees"), tr("Income"), tr("Costs"), tr("Result"), tr("Currency")]
    var rows = counted(evs, from, to).slice().sort(function (a, b) { return a.startTime - b.startTime }).map(function (e) {
        var r = eventResult(e), det = Details.detailsOf(e), t = Tickets.ticketsOf(e) || {}, d = new Date(e.startTime)
        var date = d.getFullYear() + "-" + (d.getMonth() < 9 ? "0" : "") + (d.getMonth() + 1) + "-" + (d.getDate() < 10 ? "0" : "") + d.getDate()
        var free = det.free === true || Ext.num(t.price) === 0
        return [date, Ext.str(e.title), Nights.fieldOf(e, "venue"), tr(Nights.fieldOf(e, "type")), r.attendance || "", r.capacity || "", free ? tr("yes") : tr("no"),
                Ext.str(det.access).trim() ? tr("yes") : tr("no"), r.artists, r.fees, r.income, r.costs, r.profit, r.cur]
    })
    return [head].concat(rows).map(function (row) { return row.map(csvCell).join(",") }).join("\n")
}
