.pragma library
// Network: what collectives share with each other, in the Lisboa community calendar (ADR 0011).
// Like the Funding library, it lives on one anchor event there (field fq_network = "anchor"):
//   "venue"   a venue in the directory          { name, area, capacity, access, tech, contact, deal, notes, outdoor, coords }
//   "gear"    something a collective can lend   { item, qty, owner, contact, notes }
//   "borrow"  a request to borrow gear          { gear, who, from, to, note }
//   "reply"   the lender's answer (newest wins) { borrow, status: "ok" | "no" | "returned" }
//   "crew"    a person in the crew pool         { name, skills: [..], contact, when, notes }   (they add themselves)
//   "poll"    a quick poll                      { q, options: [..], closes }                   (also on any event)
//   "vote"    one vote; the newest per person and poll counts { poll, choice }
//   "media"   a press / media contact (members only) { name, outlet, role, beats: [..], contact, city, lang, notes, source }
//   "post"    a community board post             { type, topic, title, text, offer, want, price, contact, until, status }
//   "answer"  a reply under a post               { post, text }
//   "avail"   an availability poll (also on any event)   { q, options: [..], closes }
//   "avail-ans" one person's answer, newest per person   { avail, name, yes: [i..], maybe: [i..] }
//   "idea"    a suggestion for the app itself (ADR 0022) { title, text }; "idea-vote" { idea } one per
//             person; "idea-status" { idea, status: Open|Planned|Done } from organisers, newest wins
//   "pool"    an artist in the inclusive artist pool (they add themselves; ADR 0015; logic in pool.js)
//             { name, pronouns, does: [..], genres, based, links, contact, fee, open: [..], gigs, since, self: [..], words, access, consent: [..], updated }
// Scala lets only an item's author change it, so each person edits what they added.
// Pure, no Qt.
.import "ext.js" as Ext

var MARKER = "fq_network"
var markerField = { key: MARKER, label: "Freequencies network", type: "text" }
var MEDIA_ROLES = ["Journalist", "Editor", "Radio", "Podcast", "Blog / zine", "Photographer", "Critic", "Other"]
var MEDIA_BEATS = ["Electronic / club", "Experimental", "Live music", "Arts & culture", "Queer", "Local news", "Tech", "International"]
var MEDIA_SOURCES = ["Public work contact (outlet's website, press page)", "They gave it to me / agreed to be listed", "Asked to be listed here"]
var POST_TYPES = ["Looking for", "Offering", "Selling", "Buying", "Swap"]
var POST_TOPICS = ["Band / project", "Gear", "Skills", "Space", "Other"]
var POST_STATUS = ["Open", "Done"]
// Artist pool (ADR 0015). Self-description is optional, plural and chosen by the artist; nobody else
// can set it. Kept in English in the data; the screens translate.
var POOL_DOES = ["DJ", "Live", "Band", "Vocals / MC", "Performance", "Visuals / VJ", "Sound art"]
var POOL_OPEN = ["Club nights", "Festivals", "Daytime / all-ages", "Benefits", "B2B / collabs", "Mentoring someone", "Being mentored"]
var POOL_GIGS = ["Just starting", "A few gigs", "Regular", "Touring"]
// ADR 0019: one broad "Marginalised communities" (PT "Comunidades marginalizadas", Ines's choice)
// instead of naming single groups by race or origin; anything else goes in "In your own words".
var POOL_SELF = ["Woman", "Non-binary", "Trans", "Queer / LGBTQIA+", "Marginalised communities",
                 "Disabled", "Neurodivergent", "Working-class background", "Over 40"]
// Options that were offered before and what they read as now (saved entries keep working).
var POOL_SELF_OLD = { "Black": "Marginalised communities", "Person of colour": "Marginalised communities", "Racialised person": "Marginalised communities",
                     "Roma": "Marginalised communities", "Migrant / diaspora": "Marginalised communities" }
function poolSelf(list) {
    var out = []
    ;(Array.isArray(list) ? list : []).forEach(function (x) { var y = POOL_SELF_OLD[x] || x; if (POOL_SELF.indexOf(y) >= 0 && out.indexOf(y) < 0) out.push(y) })
    return out
}
var POOL_CONSENT = "This is me, and promoters may contact me about gigs"
var SKILLS = ["Production", "Door", "Bar", "Sound", "Lights", "Security", "Stage", "Visuals", "Photo / video", "Runner", "First aid", "Driving", "Design"]

function anchorOf(events, calId) {
    var best = null
    for (var i = 0; i < (events || []).length; i++) {
        var e = events[i]
        if (!e || e.calendarId !== calId || !e.fields || e.fields[MARKER] !== "anchor") continue
        if (!best || (e.startTime || 0) < (best.startTime || 0) || (e.startTime === best.startTime && e.id < best.id)) best = e
    }
    return best
}
function anchorEvent() {
    var f = {}; f[MARKER] = "anchor"
    return { title: "Freequencies network", startTime: Date.UTC(2000, 0, 1, 12), endTime: Date.UTC(2000, 0, 1, 13), allDay: true,
             description: "Holds the shared venue directory, gear library, crew pool and polls. Don't delete it.", location: "", url: "", reminderMin: 0, fields: f }
}

// ── the forms (shared by the popup and validation) ──
function f(k, l, type, opts, max) { var x = { k: k, l: l, type: type || "text" }; if (opts) x.opts = opts; if (max) x.max = max; return x }
var SPECS = {
    venue: { t: "Venue", fields: [f("name", "Name", "text"), f("area", "Neighbourhood", "text"), f("capacity", "Capacity", "num"),
                                  f("access", "Accessibility", "long"), f("tech", "Sound, lights, backline", "long"), f("deal", "Usual deal", "text"),
                                  f("contact", "Contact (shared with Lisboa members)", "text"), f("notes", "Notes", "long"),
                                  f("outdoor", "Outdoors?", "pick", ["No", "Yes", "Partly"]), f("coords", "Coordinates for the weather (optional, e.g. 38.7139, -9.1334)", "text")], need: ["name"] },
    gear:  { t: "Gear", fields: [f("item", "What", "text"), f("qty", "How many", "num"), f("owner", "Lent by (collective)", "text"),
                                 f("contact", "Contact", "text"), f("notes", "Condition, pick-up, rules", "long")], need: ["item", "owner"] },
    crew:  { t: "Crew pool", fields: [f("name", "Your name", "text"), f("skills", "Skills", "multi", SKILLS), f("contact", "Contact", "text"),
                                      f("when", "When you're usually free", "text"), f("notes", "Notes (paid / volunteer, languages…)", "long")], need: ["name"] },
    borrow: { t: "Borrow", fields: [f("who", "Who's borrowing (collective)", "text"), f("from", "From (date)", "date"), f("to", "Until (date)", "date"),
                                    f("note", "Note for the lender", "long")], need: ["who", "from"] },
    poll:  { t: "Poll", fields: [f("q", "Question", "text"), f("options", "Options, one per line", "lines"), f("closes", "Closes (date, optional)", "date")], need: ["q", "options"] },
    media: { t: "Media contact", fields: [f("name", "Name", "text"), f("outlet", "Outlet", "text"), f("role", "Role", "pick", MEDIA_ROLES),
                                          f("beats", "Covers", "multi", MEDIA_BEATS), f("contact", "Work contact (email, phone or handle)", "text"),
                                          f("city", "City", "text"), f("lang", "Languages", "text"), f("notes", "Notes (deadlines, what they like, last story)", "long"),
                                          f("source", "Where this contact comes from", "pick", MEDIA_SOURCES)], need: ["name", "source"] },
    post:  { t: "Board post", fields: [f("type", "Kind of post", "pick", POST_TYPES), f("topic", "About", "pick", POST_TOPICS), f("title", "Title", "text"),
                                       f("text", "Details", "long"), f("offer", "What you can give (skills, a set, gear, a hand…)", "text"),
                                       f("want", "What you'd like in return (or nothing)", "text"), f("price", "Price (if selling)", "text"),
                                       f("contact", "Contact", "text"), f("until", "Until (date, optional)", "date"), f("status", "Status", "pick", POST_STATUS)],
             need: ["type", "title"] },
    answer: { t: "Reply", fields: [f("text", "Your reply", "long")], need: ["text"] },
    idea:  { t: "Idea for the app", fields: [f("title", "Your idea, in a line", "text"), f("text", "What it would help with (optional)", "long")], need: ["title"] },
    pool:  { t: "Artist pool", fields: [f("name", "Artist / project name", "text"), f("pronouns", "Pronouns (optional)", "text"),
                                        f("does", "What you do", "multi", POOL_DOES), f("genres", "Sounds / genres", "text"), f("based", "Based in", "text"),
                                        f("links", "Where to hear you (a link or handle)", "text"), f("contact", "Booking contact", "text"),
                                        f("fee", "Fee (optional: a range, or 'ask me')", "text"), f("open", "Open to", "multi", POOL_OPEN),
                                        f("gigs", "Gigs so far", "pick", POOL_GIGS), f("since", "Playing since (year, optional)", "num"),
                                        f("self", "How you describe yourself (optional)", "multi", POOL_SELF),
                                        f("words", "In your own words (optional)", "long"), f("access", "Access needs a promoter should plan for (optional)", "long"),
                                        f("consent", "Consent", "multi", [POOL_CONSENT])],
             need: ["name", "contact", "consent"] },
    avail: { t: "When can you?", fields: [f("q", "What for", "text"), f("options", "Dates or slots, one per line", "lines", null, 21), f("closes", "Closes (date, optional)", "date")], need: ["q", "options"] }
}
function clean(kind, cells) {
    var spec = SPECS[kind]; if (!spec) return { error: "Unknown kind." }
    var d = {}
    for (var i = 0; i < spec.fields.length; i++) {
        var c = spec.fields[i], v = cells ? cells[c.k] : undefined
        if (c.type === "num") {
            var s = String(v === undefined || v === null ? "" : v).trim()
            if (s === "") continue
            var n = Number(s); if (!isFinite(n) || n < 0) return { error: "%1 should be a number.", arg: c.l }
            d[c.k] = Math.round(n); continue
        }
        if (c.type === "pick") { if (c.opts.indexOf(v) >= 0) d[c.k] = v; continue }
        if (c.type === "multi" && kind === "pool" && c.k === "self") v = poolSelf(v)
        if (c.type === "multi") { var arr = Array.isArray(v) ? v.filter(function (x) { return c.opts.indexOf(x) >= 0 }) : []; if (arr.length) d[c.k] = arr; continue }
        if (c.type === "lines") {
            var ls = (Array.isArray(v) ? v : String(v || "").split("\n")).map(function (x) { return Ext.str(x).trim().slice(0, 80) }).filter(function (x) { return !!x })
            ls = ls.filter(function (x, i2) { return ls.indexOf(x) === i2 }).slice(0, c.max || 8)
            if (ls.length) d[c.k] = ls; continue
        }
        var t = Ext.str(v === undefined || v === null ? "" : String(v)).trim().slice(0, c.type === "long" ? 800 : 160)
        if (c.type === "date" && t && !/^\d{4}-\d{2}-\d{2}$/.test(t)) return { error: "Dates look like 2026-12-17." }
        if (t) d[c.k] = t
    }
    for (var j = 0; j < spec.need.length; j++) if (d[spec.need[j]] === undefined) return { error: "Fill in: %1", arg: spec.fields.filter(function (x) { return x.k === spec.need[j] })[0].l }
    if (kind === "poll" && d.options.length < 2) return { error: "A poll needs at least two options." }
    if (kind === "post" && d.status === undefined) d.status = "Open"
    if (kind === "pool" && d.since !== undefined && (d.since < 1950 || d.since > 2100)) return { error: "Playing since: a year like 2019." }
    if (kind === "venue" && d.coords !== undefined && !/^\s*-?\d{1,2}(\.\d+)?\s*[,;\s]\s*-?\d{1,3}(\.\d+)?\s*$/.test(d.coords)) return { error: "Coordinates look like 38.7139, -9.1334." }
    return { data: d }
}

// ── reading ──
function list(anchor, kind) {
    var out = Ext.itemsOf(anchor, kind)
    if (kind === "post") return out   // the board has its own order (boardOf)
    var key = kind === "venue" || kind === "crew" || kind === "media" || kind === "pool" ? "name" : kind === "gear" ? "item" : "q"
    out.sort(function (a, b) { return Ext.str(a.d[key]).localeCompare(Ext.str(b.d[key])) })
    return out
}
function search(items, q) {
    q = String(q || "").trim().toLowerCase(); if (!q) return items
    var words = q.split(/\s+/)
    return items.filter(function (x) {
        var hay = Object.keys(x.d).map(function (k) { var v = x.d[k]; return Array.isArray(v) ? v.join(" ") : String(v) }).join(" ").toLowerCase()
        return words.every(function (w) { return hay.indexOf(w) >= 0 })
    })
}
// Venues you've used in your events that aren't in the directory yet (case-insensitive).
function missingVenues(usedNames, dirItems) {
    var have = {}; (dirItems || []).forEach(function (x) { have[Ext.str(x.d.name).trim().toLowerCase()] = true })
    return (usedNames || []).filter(function (n) { return n && !have[n.trim().toLowerCase()] })
}

// Borrow requests on a piece of gear, each with its latest reply ("pending" if none).
function borrowsOf(anchor, gearId) {
    var reqs = Ext.itemsOf(anchor, "borrow").filter(function (b) { return b.d.gear === gearId })
    var replies = Ext.extOf(anchor, "reply")
    return reqs.map(function (r) {
        var best = null
        for (var i = 0; i < replies.length; i++) { var d = Ext.dataOf(replies[i]); if (d.borrow !== r.id) continue; if (!best || Ext.wallOf(replies[i]) > Ext.wallOf(best)) best = replies[i] }
        return { id: r.id, author: r.author, d: r.d, status: best ? Ext.dataOf(best).status : "pending" }
    }).sort(function (a, b) { return Ext.str(a.d.from).localeCompare(Ext.str(b.d.from)) })
}
// Is the gear out on a day (yyyy-mm-dd)? An accepted request covering that day.
function outOn(anchor, gearId, day) {
    return borrowsOf(anchor, gearId).some(function (b) { return b.status === "ok" && Ext.str(b.d.from) <= day && day <= (Ext.str(b.d.to) || Ext.str(b.d.from)) })
}

// Polls (on the network anchor or any event): options with counts; my choice; open/closed.
function pollsOf(ev) { return Ext.itemsOf(ev, "poll").filter(function (p) { return Ext.str(p.d.q) && Array.isArray(p.d.options) && p.d.options.length >= 2 }) }
function tally(ev, poll, me, now) {
    var votes = Ext.extOf(ev, "vote"), latest = {}
    for (var i = 0; i < votes.length; i++) {
        var v = votes[i], d = Ext.dataOf(v); if (d.poll !== poll.id) continue
        var a = Ext.str(v.author); if (!latest[a] || Ext.wallOf(v) > Ext.wallOf(latest[a])) latest[a] = v
    }
    var counts = poll.d.options.map(function () { return 0 }), total = 0, mine = -1
    for (var who in latest) {
        var c = Ext.dataOf(latest[who]).choice
        if (typeof c !== "number" || c < 0 || c >= counts.length) continue
        counts[c]++; total++; if (who === me) mine = c
    }
    var closes = Ext.str(poll.d.closes), closed = false
    if (closes) { var m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(closes); if (m) closed = new Date(+m[1], +m[2] - 1, +m[3], 23, 59, 59).getTime() < now }
    var max = Math.max.apply(null, counts.concat([0]))
    return { counts: counts, total: total, mine: mine, closed: closed, leaders: counts.map(function (c, i) { return c === max && max > 0 ? i : -1 }).filter(function (i) { return i >= 0 }) }
}

// ── community board: looking for / offering / selling / buying / swaps ──
// Newest first (by when it was written), open posts before done ones; expired posts (past `until`)
// count as done. Filter by type and topic ("" = any).
function boardOf(anchor, type, topic, today) {
    var xs = Ext.extOf(anchor, "post"), walls = {}
    xs.forEach(function (x) { walls[x.id] = Ext.wallOf(x) })
    return Ext.itemsOf(anchor, "post").filter(function (p) {
        return Ext.str(p.d.title) && (!type || p.d.type === type) && (!topic || p.d.topic === topic)
    }).map(function (p) {
        var until = Ext.str(p.d.until), done = p.d.status === "Done" || (!!until && !!today && until < today)
        return { id: p.id, author: p.author, d: p.d, done: done, wall: walls[p.id] || 0 }
    }).sort(function (a, b) { return (a.done - b.done) || (b.wall - a.wall) || (a.id < b.id ? -1 : 1) })
}
// Replies under a post, oldest first.
function answersOf(anchor, postId) {
    return Ext.extOf(anchor, "answer").filter(function (x) { return Ext.dataOf(x).post === postId && Ext.str(Ext.dataOf(x).text) })
        .sort(function (a, b) { return Ext.wallOf(a) - Ext.wallOf(b) })
        .map(function (x) { return { id: Ext.str(x.id), author: Ext.str(x.author), d: Ext.dataOf(x) } })
}

// ── availability polls ("when can you?", like a group scheduler) ──
function availsOf(ev) { return Ext.itemsOf(ev, "avail").filter(function (p) { return Ext.str(p.d.q) && Array.isArray(p.d.options) && p.d.options.length >= 1 }) }
function idxList(v, n) { return Array.isArray(v) ? v.filter(function (i, k) { return typeof i === "number" && i >= 0 && i < n && Math.floor(i) === i && v.indexOf(i) === k }) : [] }
// Each person's newest answer counts. Per option: who said yes, who said maybe; `best` are the
// options with the most yes (then maybe); `mine` is my answer (or null).
function availTally(ev, av, me, now) {
    var n = av.d.options.length, ans = Ext.extOf(ev, "avail-ans"), latest = {}
    for (var i = 0; i < ans.length; i++) {
        var a = ans[i], d = Ext.dataOf(a); if (d.avail !== av.id) continue
        var who = Ext.str(a.author); if (!latest[who] || Ext.wallOf(a) > Ext.wallOf(latest[who])) latest[who] = a
    }
    var rows = av.d.options.map(function (o) { return { label: o, yes: [], maybe: [] } }), people = [], mine = null
    for (var w in latest) {
        var dd = Ext.dataOf(latest[w]), name = Ext.str(dd.name).trim().slice(0, 40) || (w.slice(0, 6) || "someone")
        var yes = idxList(dd.yes, n), maybe = idxList(dd.maybe, n).filter(function (x) { return yes.indexOf(x) < 0 })
        yes.forEach(function (x) { rows[x].yes.push(name) }); maybe.forEach(function (x) { rows[x].maybe.push(name) })
        people.push(name)
        if (w === me) mine = { name: Ext.str(dd.name), yes: yes, maybe: maybe }
    }
    people.sort(); rows.forEach(function (r) { r.yes.sort(); r.maybe.sort() })
    var score = rows.map(function (r) { return r.yes.length * 2 + r.maybe.length }), top = Math.max.apply(null, score.concat([0]))
    var closes = Ext.str(av.d.closes), closed = false
    if (closes) { var m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(closes); if (m) closed = new Date(+m[1], +m[2] - 1, +m[3], 23, 59, 59).getTime() < now }
    return { rows: rows, people: people, mine: mine, closed: closed, best: top > 0 ? score.map(function (s, i) { return s === top ? i : -1 }).filter(function (i) { return i >= 0 }) : [] }
}
// Cycle one option of my answer: no → yes → maybe → no. Returns the new { yes, maybe }.
function availCycle(mine, i) {
    var yes = mine ? mine.yes.slice() : [], maybe = mine ? mine.maybe.slice() : []
    var y = yes.indexOf(i), m = maybe.indexOf(i)
    if (y >= 0) { yes.splice(y, 1); maybe.push(i) } else if (m >= 0) maybe.splice(m, 1); else yes.push(i)
    yes.sort(function (a, b) { return a - b }); maybe.sort(function (a, b) { return a - b })
    return { yes: yes, maybe: maybe }
}

// ── Ideas for the app (ADR 0022): people suggest, everyone votes once per idea, the most wanted
// go first in the next update. My vote is an item I can take back; organisers mark Planned / Done.
var IDEA_STATUS = ["Open", "Planned", "Done"]
function ideasOf(anchor, isMine, canSetStatus) {
    var votes = {}, myVote = {}, status = {}
    Ext.extOf(anchor, "idea-vote").forEach(function (x) {
        var d = Ext.dataOf(x), id = Ext.str(d.idea), a = Ext.str(x.author); if (!id || !a) return
        ;(votes[id] = votes[id] || {})[a] = true
        if (isMine && isMine(a)) myVote[id] = Ext.str(x.id)
    })
    Ext.extOf(anchor, "idea-status").slice().sort(function (a, b) { return Ext.wallOf(a) - Ext.wallOf(b) }).forEach(function (x) {
        var d = Ext.dataOf(x); if (IDEA_STATUS.indexOf(d.status) < 0) return
        if (!canSetStatus || canSetStatus(Ext.str(x.author))) status[Ext.str(d.idea)] = d.status
    })
    var order = { Planned: 0, Open: 1, Done: 2 }
    return Ext.itemsOf(anchor, "idea").filter(function (x) { return !!Ext.str(x.d.title) }).map(function (x) {
        return { id: x.id, author: x.author, d: x.d, votes: Object.keys(votes[x.id] || {}).length, myVote: myVote[x.id] || "", status: status[x.id] || "Open" }
    }).sort(function (a, b) { return (order[a.status] - order[b.status]) || (b.votes - a.votes) || Ext.str(a.d.title).localeCompare(Ext.str(b.d.title)) })
}

// ── Trocas / mutual aid (ADR 0022): the board's offers, needs and swaps where no money changes
// hands, next to the gear library. Same posts as the Notice board: one place to write, two views.
var AID_TYPES = ["Offering", "Looking for", "Swap"]
function isAid(d) { return !!d && AID_TYPES.indexOf(d.type) >= 0 && !Ext.str(d.price) }
function aidOf(anchor, kind, today) {
    // kind: "" all | "offer" (Offering + Swap) | "need" (Looking for)
    return boardOf(anchor, "", "", today).filter(function (p) {
        return isAid(p.d) && (!kind || (kind === "need" ? p.d.type === "Looking for" : p.d.type !== "Looking for"))
    })
}
