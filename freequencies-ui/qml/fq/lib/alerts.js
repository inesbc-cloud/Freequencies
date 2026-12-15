.pragma library
// Alerts (ADR 0015): what changed for me in the shared data since I last looked. Basecamp has no
// push service, but every member's install syncs the same Scala data, so each install works out its
// own alerts locally after each refresh, shows them under the bell, and (with freequencies_core
// 0.4.0+) as desktop notifications. Nothing is sent anywhere. Pure, no Qt.
//   collect(ctx)                    -> [{ key, kind, at, title, body, night?, tab? }]
//   merge(list, seen, now, first)   -> { list, unread, fresh, seen }
// ctx: { nights: [master events], meOf: function (calId) -> my address, anchor, anchorMe, now, kinds: { kind: false } }
.import "ext.js" as Ext

var KINDS = [
    { k: "night", l: "New upcoming events in shared calendars" },
    { k: "comment", l: "Comments on events I added or commented on" },
    { k: "task", l: "Tasks due in the next 24 hours" },
    { k: "board", l: "Replies to my board posts" },
    { k: "gear", l: "Requests to borrow my gear, and answers to mine" },
    { k: "poll", l: "Answers to my polls" }
]
var DAY = 86400000
var KEEP_DAYS = 30
var MAX_SEEN = 3000

function short(s, n) { s = Ext.str(s).replace(/\s+/g, " ").trim(); return s.length > n ? s.slice(0, n - 1) + "…" : s }
function on(ctx, k) { return !(ctx.kinds && ctx.kinds[k] === false) }

function collect(ctx) {
    var out = [], now = ctx.now || 0, nights = ctx.nights || []
    nights.forEach(function (e) {
        if (!e || !e.id) return
        var me = ctx.meOf ? ctx.meOf(e.calendarId) : ""
        var xs = Array.isArray(e.ext) ? e.ext : []
        if (on(ctx, "night") && me && e.creatorId && e.creatorId !== me && (e.endTime || e.startTime || 0) >= now)
            out.push({ key: "night:" + e.id, kind: "night", at: 0, title: "New: %1", targ: [short(e.title, 60)], body: "", start: e.startTime || 0, night: e.id })
        if (on(ctx, "comment") && me) {
            var cs = xs.filter(function (x) { return x && x.ns === "scala" && x.kind === "comment" && Ext.str(x.id) })
            var involved = e.creatorId === me || cs.some(function (x) { return x.author === me })
            if (involved) cs.forEach(function (x) {
                if (x.author === me) return
                out.push({ key: "comment:" + x.id, kind: "comment", at: Ext.wallOf(x) / 1000, title: "Comment on %1", targ: [short(e.title, 50)],
                           body: short(Ext.dataOf(x).text, 140), night: e.id })
            })
        }
        if (on(ctx, "task")) Ext.itemsOf(e, "task").forEach(function (t) {
            var due = Ext.num(t.d.due)
            if (t.d.done === true || due === null || due < now || due > now + DAY) return
            out.push({ key: "task:" + t.id + ":" + due, kind: "task", at: 0, due: due, title: "Due soon: %1", targ: [short(t.d.text, 60)], body: short(e.title, 60), night: e.id })
        })
    })
    var a = ctx.anchor, am = ctx.anchorMe
    if (a && am) {
        var mine = function (kind) { var m = {}; Ext.itemsOf(a, kind).forEach(function (x) { if (x.author === am) m[x.id] = x }); return m }
        if (on(ctx, "board")) {
            var posts = mine("post")
            Ext.extOf(a, "answer").forEach(function (x) {
                var d = Ext.dataOf(x), p = posts[d.post]; if (!p || x.author === am) return
                out.push({ key: "answer:" + x.id, kind: "board", at: Ext.wallOf(x) / 1000, title: "Reply to %1", targ: [short(p.d.title, 50)], body: short(d.text, 140), tab: "board" })
            })
        }
        if (on(ctx, "gear")) {
            var gear = mine("gear"), myBorrows = mine("borrow")
            Ext.extOf(a, "borrow").forEach(function (x) {
                var d = Ext.dataOf(x), g = gear[d.gear]; if (!g || x.author === am) return
                out.push({ key: "borrow:" + x.id, kind: "gear", at: Ext.wallOf(x) / 1000, title: "%1 asks to borrow %2", targ: [short(d.who, 40), short(g.d.item, 40)],
                           body: Ext.str(d.from) + (d.to && d.to !== d.from ? " → " + Ext.str(d.to) : ""), tab: "gear" })
            })
            Ext.extOf(a, "reply").forEach(function (x) {
                var d = Ext.dataOf(x); if (!myBorrows[d.borrow] || x.author === am) return
                var st = d.status === "ok" ? "Your borrow request was accepted" : d.status === "no" ? "Your borrow request was declined" : d.status === "returned" ? "Your borrowed gear was marked returned" : ""
                if (!st) return
                out.push({ key: "reply:" + x.id, kind: "gear", at: Ext.wallOf(x) / 1000, title: st, targ: [], body: "", tab: "gear" })
            })
        }
    }
    // Polls: on the network and on nights I can see; one alert per poll and new voter.
    if (on(ctx, "poll")) {
        var hosts = nights.map(function (e) { return { ev: e, me: ctx.meOf ? ctx.meOf(e.calendarId) : "" } })
        if (a && am) hosts.push({ ev: a, me: am, net: true })
        hosts.forEach(function (h) {
            if (!h.me) return
            var polls = {}
            Ext.itemsOf(h.ev, "poll").concat(Ext.itemsOf(h.ev, "avail")).forEach(function (p) { if (p.author === h.me) polls[p.id] = p })
            Ext.extOf(h.ev, "vote").concat(Ext.extOf(h.ev, "avail-ans")).forEach(function (x) {
                var d = Ext.dataOf(x), p = polls[d.poll || d.avail]; if (!p || x.author === h.me) return
                out.push({ key: "vote:" + x.id, kind: "poll", at: Ext.wallOf(x) / 1000, title: "New answer: %1", targ: [short(p.d.q, 60)],
                           body: d.name ? short(d.name, 40) : "", tab: h.net ? "polls" : "", night: h.net ? "" : h.ev.id })
            })
        })
    }
    return out
}

// Keep track of what I've seen. `seen` is { key: first-seen ms }. On the very first run (`first`),
// everything that's already there counts as seen, so a new install doesn't get a flood.
// `fresh` are the new ones since the last merge (for desktop notifications); the list is newest
// first and drops what's older than KEEP_DAYS.
function merge(list, seen, now, first) {
    var s = {}, k; for (k in (seen || {})) s[k] = seen[k]
    var fresh = []
    ;(list || []).forEach(function (x) {
        if (s[x.key] === undefined) { s[x.key] = first ? -now : now; if (!first) fresh.push(x) }
    })
    var shown = (list || []).map(function (x) {
        var when = x.at || Math.abs(s[x.key]) || now
        var y = {}; for (var kk in x) y[kk] = x[kk]; y.when = when; y.unread = s[x.key] > 0; return y
    }).filter(function (x) { return x.when >= now - KEEP_DAYS * DAY || x.kind === "task" })
      .sort(function (a, b) { return (b.when - a.when) || (a.key < b.key ? -1 : 1) })
    // forget the oldest keys past the cap
    var live = {}; (list || []).forEach(function (x) { live[x.key] = true })
    var keys = Object.keys(s).filter(function (kk) { return !live[kk] })
    if (Object.keys(s).length > MAX_SEEN) keys.sort(function (a, b) { return Math.abs(s[a]) - Math.abs(s[b]) }).slice(0, Math.max(0, Object.keys(s).length - MAX_SEEN)).forEach(function (kk) { delete s[kk] })
    return { list: shown, unread: shown.filter(function (x) { return x.unread }).length, fresh: fresh, seen: s }
}
// Mark everything read: unread entries keep their first-seen time but turn negative (= read).
function readAll(seen) { var s = {}; for (var k in (seen || {})) s[k] = -Math.abs(seen[k]); return s }
