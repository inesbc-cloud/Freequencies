.pragma library
// Joining by invite only (ADR 0017). Pure helpers, no Qt.
//
// Scala already has one-time invite tickets (Scala ADR 0022): `createInvite(cal, role)` makes a ticket,
// posts `member.invite`, and returns a link that carries the calendar key and the ticket key. Whoever
// opens it first gets the role; an owner or editor can withdraw it while it's unused. Freequencies
// builds the collective's invite on top of that:
//
//   • one invite = one ticket in each of the collective's calendars, packed into ONE code
//     ("fqinv1.…") the person pastes into Join with an invite;
//   • a shared record of it (ext item "invite" on the collective's members anchor) so every organiser
//     sees who it's for, who sent it, when it expires, and can withdraw it;
//   • the person posts a "joined" item with their name when they arrive, so the collective sees
//     names, not addresses;
//   • expiry: the joining app refuses an expired code, and every organiser's app withdraws pending
//     tickets once their invite has expired.
//
// Members anchor: an all-day event on 1 Jan 2000 (field fq_members = "anchor") in the collective's
// home calendar, hidden from every view, like the Network and Funding anchors.
.import "ext.js" as Ext

var MARKER = "fq_members"
var PREFIX = "fqinv1."
var DAY = 86400000

// The two roles a collective hands out, and the Scala role behind each.
var ROLES = [
    { k: "member",    scala: "viewer", title: "Member",
      desc: "Sees every night, comments, takes tasks, answers polls and posts on the boards. Doesn't add or change nights." },
    { k: "organiser", scala: "editor", title: "Organiser",
      desc: "Everything a member does, plus adds and changes nights and invites people." }
]
var EXPIRY = [
    { days: 1,  title: "1 day" },
    { days: 7,  title: "7 days" },
    { days: 30, title: "30 days" }
]
var DEFAULT_DAYS = 7

function roleOf(k) { for (var i = 0; i < ROLES.length; i++) if (ROLES[i].k === k) return ROLES[i]; return ROLES[0] }
// A Scala role as the collective names it.
function roleTitle(scalaRole) {
    if (scalaRole === "owner") return "Organiser · owner"
    if (scalaRole === "editor" || scalaRole === "admin") return "Organiser"
    if (scalaRole === "viewer") return "Member"
    return ""
}

// ── calendars ──
// Can `addr` invite to (and manage members of) this calendar? Same rule as Scala: owner or editor.
function canManage(cal, addr) {
    if (!cal || !addr) return false
    if (cal.owner && cal.owner === addr) return true
    var r = (cal.roles || {})[addr]
    return r === "editor" || r === "admin"
}
function anchorOf(events, calIds) {
    var ok = {}, best = null
    for (var c = 0; c < (calIds || []).length; c++) ok[calIds[c]] = true
    for (var i = 0; i < (events || []).length; i++) {
        var e = events[i]
        if (!e || !ok[e.calendarId] || !e.fields || e.fields[MARKER] !== "anchor") continue
        if (!best || (e.startTime || 0) < (best.startTime || 0) || (e.startTime === best.startTime && e.id < best.id)) best = e
    }
    return best
}
function isAnchor(e) { return !!(e && e.fields && e.fields[MARKER] === "anchor") }
function anchorEvent(collective) {
    var f = {}; f[MARKER] = "anchor"
    return { title: "Freequencies members", startTime: Date.UTC(2000, 0, 1, 12), endTime: Date.UTC(2000, 0, 1, 13), allDay: true,
             description: "Holds " + (collective || "the collective") + "'s invites and member names. Don't delete it.",
             location: "", url: "", reminderMin: 0, fields: f }
}
// The home calendar: the one holding the anchor, else the first Freequencies calendar I can manage.
function homeCal(cals, anchor, addrOf) {
    var i
    if (anchor) for (i = 0; i < cals.length; i++) if (cals[i].id === anchor.calendarId) return cals[i]
    for (i = 0; i < cals.length; i++) if (canManage(cals[i], addrOf(cals[i]))) return cals[i]
    return null
}
// An invite covers the calendars I can manage; the home calendar always.
function invitable(cals, addrOf) { return (cals || []).filter(function (c) { return canManage(c, addrOf(c)) }) }
// Calendars anyone with the old plain link can add nights to (Open / Collaborative): invite-only
// needs them Closed.
function openCals(cals) { return (cals || []).filter(function (c) { return c && c.open !== false }) }

// ── the code ──
var B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
function b64(s) {   // s: ASCII only
    var out = "", i
    for (i = 0; i < s.length; i += 3) {
        var a = s.charCodeAt(i), b = i + 1 < s.length ? s.charCodeAt(i + 1) : -1, c = i + 2 < s.length ? s.charCodeAt(i + 2) : -1
        var n = (a << 16) | ((b < 0 ? 0 : b) << 8) | (c < 0 ? 0 : c)
        out += B64[(n >> 18) & 63] + B64[(n >> 12) & 63] + (b < 0 ? "" : B64[(n >> 6) & 63]) + (c < 0 ? "" : B64[n & 63])
    }
    return out
}
function unb64(s) {
    var out = "", bits = 0, val = 0
    for (var i = 0; i < s.length; i++) {
        var v = B64.indexOf(s[i]); if (v < 0) return null
        val = (val << 6) | v; bits += 6
        if (bits >= 8) { bits -= 8; out += String.fromCharCode((val >> bits) & 255) }
    }
    return out
}
// JSON with every non-ASCII character escaped (\uXXXX), so the code is plain ASCII and names keep
// their accents.
function asciiJson(o) {
    return JSON.stringify(o).replace(/[\u007f-￿]/g, function (ch) { return "\\u" + ("0000" + ch.charCodeAt(0).toString(16)).slice(-4) })
}
function str(v, max) { return Ext.str(v).replace(/\s+/g, " ").trim().slice(0, max || 80) }

// inv = { collective, forName, by, role: "member"|"organiser", exp (ms), record (ext id),
//         links: [{ cal, name, link }] }
function encode(inv) {
    var o = { v: 1, n: str(inv.collective), f: str(inv.forName), b: str(inv.by), r: roleOf(inv.role).k,
              e: Number(inv.exp) || 0, id: str(inv.record, 120), l: [] }
    for (var i = 0; i < (inv.links || []).length; i++) {
        var x = inv.links[i]
        if (x && typeof x.link === "string" && x.link.indexOf("scala://") === 0) o.l.push({ c: str(x.cal, 120), n: str(x.name), u: x.link })
    }
    return PREFIX + b64(asciiJson(o))
}
// Finds a code anywhere in pasted text (the whole invite message is fine).
function decode(text) {
    var m = /fqinv1\.([A-Za-z0-9_-]+)/.exec(String(text || ""))
    if (!m) return { ok: false, error: "That isn't a Freequencies invite code." }
    var raw = unb64(m[1]), o = null
    try { o = raw === null ? null : JSON.parse(raw) } catch (e) { o = null }
    if (!o || o.v !== 1 || !Array.isArray(o.l)) return { ok: false, error: "This invite code is damaged. Ask for it again, and copy all of it." }
    var links = []
    for (var i = 0; i < o.l.length; i++) {
        var x = o.l[i]
        if (x && typeof x.u === "string" && x.u.indexOf("scala://") === 0 && x.u.indexOf("inv=") > 0) links.push({ cal: str(x.c, 120), name: str(x.n), link: x.u })
    }
    if (!links.length) return { ok: false, error: "This invite code is damaged. Ask for it again, and copy all of it." }
    return { ok: true, invite: { collective: str(o.n), forName: str(o.f), by: str(o.b), role: roleOf(o.r).k,
                                 exp: Number(o.e) || 0, record: str(o.id, 120), links: links } }
}
function isCode(text) { return /fqinv1\.[A-Za-z0-9_-]{8,}/.test(String(text || "")) }
function expired(inv, now) { return !!inv && inv.exp > 0 && now >= inv.exp }
function expiryOf(days, now) { var d = Number(days); if (!(d > 0)) d = DEFAULT_DAYS; return now + Math.min(d, 90) * DAY }

// The message to send with the code. t = the app's translator (Fq.t), optional.
function message(inv, dateText, t) {
    var tr = t || function (x, a) { var o = x; for (var i = 0; a && i < a.length; i++) o = o.split("%" + (i + 1)).join(String(a[i])); return o }
    var nm = str(inv.forName), c = str(inv.collective)
    var where = !c ? tr("our collective on Freequencies") : /^freequencies$/i.test(c) ? "Freequencies" : tr("%1 on Freequencies", [c])
    return (nm ? tr("Hi %1!", [nm]) + " " : "") + tr("You're invited to %1, as %2.", [where, tr(roleOf(inv.role).title).toLowerCase()]) + "\n"
        + tr("Open Freequencies, choose Join with an invite, and paste this code. It works once and runs out on %1. Keep it to yourself.", [dateText || "?"])
        + "\n\n" + inv.code
}

// ── the shared record (ext "invite" on the anchor) and arrivals (ext "joined") ──
// data = { for, role, by, exp, tickets: [{ cal, ticket }] } — ticket ADDRESSES only (public in the
// log anyway); the ticket keys never leave the inviting device except inside the code.
function recordData(inv, tickets) {
    var t = []
    for (var i = 0; i < (tickets || []).length; i++) if (tickets[i] && tickets[i].cal && tickets[i].ticket) t.push({ cal: String(tickets[i].cal), ticket: String(tickets[i].ticket) })
    return { for: str(inv.forName), role: roleOf(inv.role).k, by: str(inv.by), exp: Number(inv.exp) || 0, tickets: t }
}
// Status of one invite against the calendars' folded pending tickets (cal.invites).
//   waiting  — at least one ticket still pending, not expired
//   expired  — past its date with tickets still pending (organisers' apps withdraw them)
//   used     — no ticket pending any more (claimed; a withdrawn invite's record is deleted)
function statusOf(d, calsById, now, joinedBy) {
    var pending = 0, known = 0
    var ts = Array.isArray(d.tickets) ? d.tickets : []
    for (var i = 0; i < ts.length; i++) {
        var c = calsById[ts[i].cal]; if (!c) continue
        known++
        if (c.invites && c.invites[ts[i].ticket]) pending++
    }
    if (joinedBy) return "joined"
    if (!known) return "unknown"
    if (pending && d.exp > 0 && now >= d.exp) return "expired"
    return pending ? "waiting" : "used"
}
function invitesOf(anchor, calsById, now) {
    var arrivals = arrivalsOf(anchor), out = []
    var xs = Ext.itemsOf(anchor, "invite")
    for (var i = 0; i < xs.length; i++) {
        var d = xs[i].d, joined = arrivals.byInvite[xs[i].id] || null
        out.push({ id: xs[i].id, author: xs[i].author, d: d, joined: joined, status: statusOf(d, calsById, now, joined) })
    }
    var rank = { waiting: 0, expired: 1, joined: 2, used: 3, unknown: 4 }
    out.sort(function (a, b) { return (rank[a.status] - rank[b.status]) || ((b.d.exp || 0) - (a.d.exp || 0)) })
    return out
}
// Pending tickets of expired invites that `canWithdraw(calId)` allows me to withdraw.
function toWithdraw(anchor, calsById, now, canWithdraw) {
    var out = [], xs = Ext.itemsOf(anchor, "invite")
    for (var i = 0; i < xs.length; i++) {
        var d = xs[i].d
        if (!(d.exp > 0 && now >= d.exp) || !Array.isArray(d.tickets)) continue
        for (var j = 0; j < d.tickets.length; j++) {
            var t = d.tickets[j], c = calsById[t.cal]
            if (c && c.invites && c.invites[t.ticket] && canWithdraw(t.cal)) out.push({ cal: t.cal, ticket: t.ticket })
        }
    }
    return out
}
function joinedData(name, record) { return { name: str(name, 60), invite: str(record, 120) } }
// Names people gave when they arrived: newest per author wins.
function arrivalsOf(anchor) {
    var xs = Ext.extOf(anchor, "joined"), byAuthor = {}, byInvite = {}
    xs.sort(function (a, b) { return Ext.wallOf(a) - Ext.wallOf(b) })
    for (var i = 0; i < xs.length; i++) {
        var d = Ext.dataOf(xs[i]), a = Ext.str(xs[i].author); if (!a) continue
        byAuthor[a] = { name: str(d.name, 60), invite: str(d.invite, 120) }
        if (byAuthor[a].invite && !byInvite[byAuthor[a].invite]) byInvite[byAuthor[a].invite] = { addr: a, name: byAuthor[a].name }
    }
    return { byAuthor: byAuthor, byInvite: byInvite }
}
// Have I already said hello on this anchor?
function saidHello(anchor, addr) { return !!addr && !!arrivalsOf(anchor).byAuthor[addr] }

// ── people ──
// Everyone with a role in the home calendar, with a name when they gave one (or the invite they
// used named them). Organisers first, then by name.
function peopleOf(home, anchor) {
    if (!home) return []
    var arr = arrivalsOf(anchor).byAuthor, names = {}
    var inv = Ext.itemsOf(anchor, "invite"), byId = {}
    for (var k = 0; k < inv.length; k++) byId[inv[k].id] = inv[k].d
    var out = []
    function add(addr, role) {
        var a = arr[addr] || null
        var nm = a && a.name ? a.name : (a && a.invite && byId[a.invite] ? str(byId[a.invite].for) : "")
        out.push({ addr: addr, role: role, title: roleTitle(role), name: nm, owner: role === "owner" })
    }
    if (home.owner) add(home.owner, "owner")
    var r = home.roles || {}
    for (var m in r) if (m !== home.owner) add(m, r[m] === "admin" ? "editor" : r[m])
    var rank = { owner: 0, editor: 1, viewer: 2 }
    out.sort(function (a, b) { return (rank[a.role] - rank[b.role]) || (a.name || "~").localeCompare(b.name || "~") || a.addr.localeCompare(b.addr) })
    return out
}
// People who wrote something in the collective's calendars without having a role there: they came
// in with an old plain link, before invites. An organiser can let them in (or ignore them).
function strangersOf(cals, events, anchor) {
    var arr = arrivalsOf(anchor).byAuthor, seen = {}, out = []
    var byId = {}
    for (var i = 0; i < (cals || []).length; i++) byId[cals[i].id] = cals[i]
    function note(calId, addr) {
        var c = byId[calId]; if (!c || !addr) return
        if (addr === c.owner || (c.roles || {})[addr]) return
        if (seen[addr]) return
        seen[addr] = true
        out.push({ addr: addr, cal: calId, name: arr[addr] ? arr[addr].name : "" })
    }
    for (var j = 0; j < (events || []).length; j++) {
        var e = events[j]; if (!e || !byId[e.calendarId]) continue
        note(e.calendarId, Ext.str(e.creatorId))
        var xs = Array.isArray(e.ext) ? e.ext : []
        for (var x = 0; x < xs.length; x++) note(e.calendarId, Ext.str(xs[x] && xs[x].author))
    }
    return out
}
