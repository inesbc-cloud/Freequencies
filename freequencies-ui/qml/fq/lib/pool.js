.pragma library
// Inclusive artist pool (ADR 0015): artists add themselves to the Network anchor (ext kind "pool",
// fields in network.js SPECS.pool) so promoters who want a more varied line-up know where to start.
// Self-description is optional and chosen by the artist alone; nobody can label anyone else, and
// whoever added an entry is the only one who can change or remove it. Pure, no Qt.
//   entries(anchor, filters, today) -> [{ id, author, d, stale }] in a fair daily order
//   stale(d, today)                 -> true when the entry wasn't confirmed in the last 12 months
//   facets(entries)                 -> how many entries tick each option (for the filter chips)
.import "ext.js" as Ext
.import "network.js" as Network

// A fair order: shuffled once a day (seeded by the date), so the same names aren't always on top
// and nobody is first because of the alphabet. Stale entries go last.
function hash(s) { var h = 2166136261; for (var i = 0; i < s.length; i++) { h ^= s.charCodeAt(i); h = (h * 16777619) >>> 0 } return h }
function stale(d, today) {
    var t = /^(\d{4})(-\d{2}-\d{2})$/.exec(Ext.str(today)); if (!t) return false
    var u = Ext.str(d && d.updated); if (!/^\d{4}-\d{2}-\d{2}$/.test(u)) return true
    return u < (+t[1] - 1) + t[2]
}
// Older entries may carry options that were renamed (network.js POOL_SELF_OLD): read them as now.
function withSelf(x) {
    if (!x || !x.d || !Array.isArray(x.d.self)) return x
    var d = {}; for (var k in x.d) d[k] = x.d[k]; d.self = Network.poolSelf(x.d.self)
    return { id: x.id, author: x.author, d: d }
}
// Emerging (playing 2 years or less) / Veteran (10 years or more), from the year they gave (ADR 0022).
var STAGES = ["Emerging", "Veteran"]
function stageOf(since, year) {
    var s = Number(since), y = Number(year); if (!isFinite(s) || !isFinite(y) || s < 1950 || s > y) return ""
    return y - s <= 2 ? "Emerging" : y - s >= 10 ? "Veteran" : ""
}
function yearOf(today) { var m = /^(\d{4})/.exec(Ext.str(today)); return m ? +m[1] : new Date().getFullYear() }
function has(list, x) { return Array.isArray(list) && list.indexOf(x) >= 0 }
// filters: { does, open, self, gigs, shortlist: { id: true } | null, q }
function entries(anchor, filters, today) {
    var fl = filters || {}
    var xs = Network.list(anchor, "pool").map(withSelf).filter(function (x) {
        return Ext.str(x.d.name) && Array.isArray(x.d.consent) && x.d.consent.length > 0
    }).filter(function (x) {
        return (!fl.does || has(x.d.does, fl.does)) && (!fl.open || has(x.d.open, fl.open)) && (!fl.self || has(x.d.self, fl.self))
            && (!fl.gigs || x.d.gigs === fl.gigs) && (!fl.stage || stageOf(x.d.since, yearOf(today)) === fl.stage) && (!fl.shortlist || !!fl.shortlist[x.id])
    })
    xs = Network.search(xs, fl.q)
    var seed = Ext.str(today)
    var yr = yearOf(today)
    return xs.map(function (x) { return { id: x.id, author: x.author, d: x.d, stale: stale(x.d, today), k: hash(seed + "|" + x.id) } })
        .sort(function (a, b) { return (a.stale - b.stale) || (a.k - b.k) || (a.id < b.id ? -1 : 1) })
        .map(function (x) { return { id: x.id, author: x.author, d: x.d, stale: x.stale, stage: stageOf(x.d.since, yr) } })
}
function facets(list) {
    var out = {}
    ;(list || []).forEach(function (x) {
        ["does", "open", "self"].forEach(function (k) { (Array.isArray(x.d[k]) ? x.d[k] : []).forEach(function (v) { out[k + ":" + v] = (out[k + ":" + v] || 0) + 1 }) })
        if (x.d.gigs) out["gigs:" + x.d.gigs] = (out["gigs:" + x.d.gigs] || 0) + 1
        if (x.stage) out["stage:" + x.stage] = (out["stage:" + x.stage] || 0) + 1
    })
    return out
}
// Is this person already in the pool (my own entry on this anchor)?
function mine(anchor, me) { return Network.list(anchor, "pool").filter(function (x) { return !!me && x.author === me })[0] || null }

// "Where to start": short, practical, shown above the pool. EN keys; translated in i18n.js.
var GUIDE = [
    "Book more than one person from outside your usual circle on the same bill: one name on its own is a token.",
    "Pay everyone the same way for the same slot. Say the fee up front.",
    "Ask about access needs and plan for them (step-free, quiet room, travel, set time).",
    "Give newer artists a real slot, not only the opener, and offer a B2B or a mentor.",
    "Have a safer-space policy and someone on the night who owns it.",
    "Use only what people chose to share here. Never guess, and never announce anyone by a label they didn't ask for."
]
// Wider networks to look at (public, international databases and pledges). Checked live 2026-12-15.
var ELSEWHERE = [
    { l: "female:pressure (women, trans and non-binary artists in electronic music)", u: "https://femalepressure.net/fempress.html" },
    { l: "Keychange (gender-balance pledge for festivals and venues)", u: "https://www.keychange.eu/the-pledge" },
    { l: "shesaid.so (women and gender minorities in music)", u: "https://shesaid.so/about" }
]
