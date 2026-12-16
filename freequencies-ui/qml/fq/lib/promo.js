.pragma library
// Promo studio: posts and stories made from a night's own data. Each template is one stage of a
// campaign (announce, line-up, artist cards, timetable, countdown, tickets, thank you); "plan the
// campaign" puts them in the night's social planner with dates. Words on the images in PT or EN.
// Pure functions, no Qt: the canvas (fq/views/PromoCanvas.qml) draws what fill() returns.
.import "ext.js" as Ext

var DAY = 86400000
var SIZES = {
    feed:   { w: 1080, h: 1350, label: "Feed 4:5" },
    square: { w: 1080, h: 1080, label: "Square" },
    story:  { w: 1080, h: 1920, label: "Story" }
}
var SIZE_ORDER = ["feed", "square", "story"]

var TEMPLATES = {
    announce:  { label: "Announce", blurb: "Save the date: name, date, venue", t: 28 },
    lineup:    { label: "Line-up", blurb: "Every artist on the bill", t: 14 },
    artist:    { label: "Artist card", blurb: "One post per artist", t: 10 },
    timetable: { label: "Timetable", blurb: "Set times, for the day before", t: 1 },
    countdown: { label: "Countdown", blurb: "Tonight / tomorrow / this Saturday", t: 0 },
    tickets:   { label: "Tickets", blurb: "On sale, last tickets, sold out", t: 7 },
    thanks:    { label: "Thank you", blurb: "The recap the day after", t: -1 }
}
var TEMPLATE_ORDER = ["announce", "lineup", "artist", "timetable", "countdown", "tickets", "thanks"]

// ── Artist side (ADR 0023): the same studio for an artist's own news. Promo has two sides,
// Promoter (the templates above, made from a night) and Artist (these, made from your own name,
// your dates and your releases). Keys differ from the promoter ones so a post knows its side.
var ARTIST_TEMPLATES = {
    tour:    { label: "Tour dates", blurb: "Every date: day, city, venue", t: 30, side: "artist" },
    gig:     { label: "Playing at", blurb: "One show: where and when you play", t: 7, side: "artist" },
    release: { label: "Release", blurb: "New single, EP or album: title and date", t: 28, side: "artist" },
    outnow:  { label: "Out now", blurb: "Release day: it's out, where to listen", t: 0, side: "artist" },
    mix:     { label: "New mix", blurb: "A mix, radio show or podcast episode", t: 0, side: "artist" },
    booking: { label: "Bookings open", blurb: "Your free dates and how to book you", t: 0, side: "artist" },
    athanks: { label: "Thank you", blurb: "After a show, a tour or a release", t: -1, side: "artist" }
}
var ARTIST_ORDER = ["tour", "gig", "release", "outnow", "mix", "booking", "athanks"]
for (var ak in ARTIST_TEMPLATES) TEMPLATES[ak] = ARTIST_TEMPLATES[ak]
var SIDES = ["promoter", "artist"]
function sideOf(tpl) { return ARTIST_TEMPLATES[tpl] ? "artist" : "promoter" }
function orderOf(side) { return side === "artist" ? ARTIST_ORDER : TEMPLATE_ORDER }
var RELEASE_KINDS = ["single", "ep", "album", "mixtape"]
var TICKET_STATES = ["onsale", "last", "soldout", "free"]

var WORDS = {
    en: { tonight: "TONIGHT", tomorrow: "TOMORROW", this_: "THIS ", inDays: "IN %d DAYS", lineup: "LINE-UP", timetable: "TIMETABLE",
          onsale: "TICKETS ON SALE", last: "LAST TICKETS", soldout: "SOLD OUT", free: "FREE ENTRY", thanks: "THANK YOU", with_: "WITH",
          days: ["SUNDAY", "MONDAY", "TUESDAY", "WEDNESDAY", "THURSDAY", "FRIDAY", "SATURDAY"],
          months: ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"],
          tour: "TOUR", dates: "LIVE DATES", playing: "PLAYING", out: "OUT %s", outnow: "OUT NOW", newmix: "NEW MIX", booking: "BOOKINGS OPEN",
          kinds: { single: "NEW SINGLE", ep: "NEW EP", album: "NEW ALBUM", mixtape: "NEW MIXTAPE" } },
    pt: { tonight: "HOJE", tomorrow: "AMANHÃ", this_: "ESTE ", inDays: "DAQUI A %d DIAS", lineup: "CARTAZ", timetable: "HORÁRIOS",
          onsale: "BILHETES À VENDA", last: "ÚLTIMOS BILHETES", soldout: "ESGOTADO", free: "ENTRADA LIVRE", thanks: "OBRIGADA", with_: "COM",
          days: ["DOMINGO", "SEGUNDA", "TERÇA", "QUARTA", "QUINTA", "SEXTA", "SÁBADO"],
          months: ["JAN", "FEV", "MAR", "ABR", "MAI", "JUN", "JUL", "AGO", "SET", "OUT", "NOV", "DEZ"],
          tour: "TOUR", dates: "DATAS", playing: "A TOCAR", out: "SAI A %s", outnow: "JÁ SAIU", newmix: "MIX NOVA", booking: "DATAS DISPONÍVEIS",
          kinds: { single: "NOVO SINGLE", ep: "NOVO EP", album: "NOVO ÁLBUM", mixtape: "NOVA MIXTAPE" } }
}
function W(lang) { return WORDS[lang] || WORDS.en }
function pad(n) { return (n < 10 ? "0" : "") + n }
function hm(ms) { var d = new Date(ms); return pad(d.getHours()) + ":" + pad(d.getMinutes()) }
// "SAT 28 NOV · 23:00–05:00"
function whenLine(start, end, lang) {
    if (typeof start !== "number") return ""
    var w = W(lang), d = new Date(start)
    var s = w.days[d.getDay()].slice(0, 3) + " " + d.getDate() + " " + w.months[d.getMonth()] + " · " + hm(start)
    return typeof end === "number" && end > start ? s + "–" + hm(end) : s
}
// "TONIGHT" on show day, "TOMORROW", "THIS SATURDAY" within a week, "IN 12 DAYS" further; "" once past.
function countdown(start, now, lang) {
    var w = W(lang)
    var a = new Date(now), b = new Date(start)
    var days = Math.round((new Date(b.getFullYear(), b.getMonth(), b.getDate()) - new Date(a.getFullYear(), a.getMonth(), a.getDate())) / DAY)
    if (days < 0) return ""
    if (days === 0) return w.tonight
    if (days === 1) return w.tomorrow
    if (days < 7) return w.this_ + w.days[b.getDay()]
    return w.inDays.replace("%d", days)
}
function up(s) { return Ext.str(s).toUpperCase() }

// What the canvas draws. f: { title, venue, start, end, lineup: [{name, set}], artist, extra, ticket, price, lang, now }
// Returns { kicker, big, lines: [..], rows: [[time, name]], foot }
function fill(tpl, f) {
    f = f || {}
    if (ARTIST_TEMPLATES[tpl]) return fillArtist(tpl, f)
    var w = W(f.lang), title = up(f.title) || (f.lang === "pt" ? "NOME DO EVENTO" : "NAME OF THE EVENT")
    var when = whenLine(f.start, f.end, f.lang), venue = up(f.venue)
    var foot = [when, venue].filter(function (x) { return !!x }).join("\n")
    var names = (f.lineup || []).map(function (b) { return up(b.name) }).filter(function (x) { return !!x })
    var extra = Ext.str(f.extra).trim()
    if (tpl === "artist") return { kicker: title, big: up(f.artist) || "ARTIST NAME", lines: extra ? [extra] : [], rows: [], foot: foot }
    if (tpl === "lineup") return { kicker: w.lineup, big: title, lines: names.length ? names : ["ARTIST ONE", "ARTIST TWO"], rows: [], foot: foot }
    if (tpl === "timetable") {
        var rows = (f.lineup || []).filter(function (b) { return Ext.str(b.name) }).map(function (b) {
            var m = /(\d{1,2})[:.h](\d{2})/.exec(Ext.str(b.set)); return [m ? pad(Number(m[1])) + ":" + m[2] : "", up(b.name)] })
        rows.sort(function (a, b) { return setKey(a[0]) - setKey(b[0]) })
        return { kicker: w.timetable, big: title, lines: [], rows: rows.length ? rows : [["23:00", "ARTIST ONE"], ["01:00", "ARTIST TWO"]], foot: foot }
    }
    if (tpl === "countdown") return { kicker: title, big: countdown(f.start, f.now || Date.now(), f.lang) || title, lines: names.length ? [w.with_ + " " + names.join(" · ")] : [], rows: [], foot: foot }
    if (tpl === "tickets") {
        var st = TICKET_STATES.indexOf(f.ticket) >= 0 ? f.ticket : "onsale"
        return { kicker: title, big: w[st], lines: [Ext.str(f.price).trim(), extra].filter(function (x) { return !!x }), rows: [], foot: foot }
    }
    if (tpl === "thanks") return { kicker: title, big: w.thanks, lines: extra ? [extra] : [], rows: [], foot: venue }
    return { kicker: "", big: title, lines: [names.length ? w.with_ + " " + names.join(" · ") : "", extra].filter(function (x) { return !!x }), rows: [], foot: foot }
}
// "28 NOV"
function dayMonth(ms, lang) { if (typeof ms !== "number") return ""; var w = W(lang), d = new Date(ms); return d.getDate() + " " + w.months[d.getMonth()] }
// Dates typed by hand, one per line: "28/01 Lisboa, Desterro" or "28.01.2027 Porto". Without a
// year it's the next 28 January from now. Lines that don't start with a date are left out.
function parseDates(text, now) {
    var out = [], ref = new Date(typeof now === "number" ? now : Date.now())
    Ext.str(text).split(/\n/).forEach(function (line) {
        var m = /^\s*(\d{1,2})[\/.-](\d{1,2})(?:[\/.-](\d{2,4}))?\s*[-–·,]?\s*(.*)$/.exec(line); if (!m) return
        var d = Number(m[1]), mo = Number(m[2]) - 1; if (d < 1 || d > 31 || mo < 0 || mo > 11) return
        var y = m[3] ? (m[3].length === 2 ? 2000 + Number(m[3]) : Number(m[3])) : ref.getFullYear()
        var at = new Date(y, mo, d, 23, 0, 0, 0)
        if (!m[3] && at.getTime() < new Date(ref.getFullYear(), ref.getMonth(), ref.getDate()).getTime()) at.setFullYear(y + 1)
        var parts = m[4].split(",").map(function (x) { return x.trim() })
        out.push({ start: at.getTime(), city: parts[0] || "", venue: parts.slice(1).join(", ") })
    })
    return out
}
// Artist side. f adds: me (your artist name), dates [{start, city, venue}], kind (RELEASE_KINDS),
// title = the release / mix / show name. Returns the same shape as fill().
function fillArtist(tpl, f) {
    var w = W(f.lang), me = up(f.me) || (f.lang === "pt" ? "NOME ARTÍSTICO" : "ARTIST NAME"), title = up(f.title), venue = up(f.venue)
    var extra = Ext.str(f.extra).trim(), when = whenLine(f.start, f.end, f.lang)
    var dates = (f.dates || []).filter(function (x) { return x && typeof x.start === "number" }).slice().sort(function (a, b) { return a.start - b.start })
    var rows = dates.map(function (x) { return [dayMonth(x.start, f.lang), [up(x.city), up(x.venue)].filter(function (y) { return !!y }).join(" · ") || (tpl === "booking" ? "" : "TBA")] })
    if (tpl === "tour") return { kicker: me, big: title || w.tour, lines: [], rows: rows.length ? rows : [["28 NOV", "LISBOA · VENUE"], ["05 DEC", "PORTO · VENUE"]], foot: extra }
    if (tpl === "gig") return { kicker: me + " · " + w.playing, big: title || venue || (f.lang === "pt" ? "NOME DA NOITE" : "NAME OF THE NIGHT"),
                                lines: title && venue ? [venue] : [], rows: [], foot: [when, up(f.city)].concat(extra ? [extra] : []).filter(function (x) { return !!x }).join("\n") }
    var kind = w.kinds[f.kind] || w.kinds.ep
    if (tpl === "release") return { kicker: me + " · " + kind, big: title || (f.lang === "pt" ? "TÍTULO" : "TITLE"),
                                    lines: typeof f.start === "number" ? [w.out.replace("%s", dayMonth(f.start, f.lang))] : [], rows: [], foot: extra }
    if (tpl === "outnow") return { kicker: me, big: title || (f.lang === "pt" ? "TÍTULO" : "TITLE"), lines: [w.outnow], rows: [], foot: extra }
    if (tpl === "mix") return { kicker: me + " · " + w.newmix, big: title || w.newmix, lines: [], rows: [], foot: extra }
    if (tpl === "booking") return { kicker: me, big: w.booking, lines: [], rows: rows, foot: extra }
    return { kicker: me, big: w.thanks, lines: [title, venue].filter(function (x) { return !!x }), rows: [], foot: extra }
}
function setKey(t) { var m = /^(\d{2}):(\d{2})$/.exec(t || ""); if (!m) return 1e6; var h = Number(m[1]); return (h < 12 ? h + 24 : h) * 60 + Number(m[2]) }
// Big text shrinks with its length so a long name still fits on one or two lines.
function bigSize(text, width) {
    var n = Math.max(1, Ext.str(text).length)
    return Math.max(72, Math.min(260, Math.round(width * 1.9 / Math.max(6, n))))
}

// File name: "freequencies-02-artist-dj-um-feed.png"
function slug(s) { return Ext.str(s).toLowerCase().normalize ? Ext.str(s).toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "").replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "").slice(0, 40) : Ext.str(s).toLowerCase().replace(/[^a-z0-9]+/g, "-") }
function fileName(tpl, title, artist, size) {
    return [slug(title) || (ARTIST_TEMPLATES[tpl] ? slug(artist) || "artist" : "night"), tpl, tpl === "artist" ? slug(artist) : "", size].filter(function (x) { return !!x }).join("-") + ".png"
}

// ── Campaign planner (fq/views/CampaignView.qml) ──
// The campaign: one post per stage, dated from show day (artists spread over T-10…T-3), on the
// channels a DIY night actually uses: Instagram feed and stories, listings (RA / Luma / Lisboa),
// the group chats (Telegram / WhatsApp broadcast), the newsletter, posters on the street.
// Stages already in the planner (same text) are skipped. Returns post data for ext kind "post";
// tpl names the asset template that goes with it ("" = no image needed). With now, a late start
// squeezes the run-up into the days that are left instead of dating posts in the past.
function campaign(night, lineupNames, existing, now) {
    var start = night && night.startTime
    if (typeof start !== "number") return []
    var title = Ext.str(night.title) || "the event", out = [], have = {}
    ;(existing || []).forEach(function (p) { have[Ext.str(p.d && p.d.text)] = true })
    var left = typeof now === "number" ? daysBefore(now, start) : 1e9
    var k = left >= 30 ? 1 : Math.max(0, left - 0.5) / 30, seq = 0
    function add(t, text, channel, tpl, hour) {
        if (t > 0 && k < 1) t = Math.round(t * k)
        // stage order breaks ties: posts squeezed onto one day keep the run-up's order
        var at = new Date(start - t * DAY); at.setHours(hour !== undefined ? hour : (t <= 0 ? 12 : 18), 0, seq++ % 60, 0)
        if (!have[text]) out.push({ text: text, channel: channel, tpl: tpl, when: at.getTime(), done: false })
    }
    add(30, "List it: " + title, "Listings", "", 11)
    add(28, "Announce: " + title, "Instagram", "announce")
    add(21, "Posters up around town", "Posters", "announce", 15)
    add(14, "Line-up reveal: " + title, "Instagram", "lineup")
    add(14, "Newsletter: " + title, "Newsletter", "", 10)
    var names = (lineupNames || []).filter(function (x) { return !!x })
    for (var i = 0; i < names.length; i++) {
        var t = names.length === 1 ? 7 : Math.round(10 - i * 7 / (names.length - 1))
        add(t, "Artist card: " + names[i], "Instagram", "artist")
    }
    add(7, "Tickets: " + title, "Instagram", "tickets")
    add(7, "Group chats: " + title, "Telegram", "", 19)
    add(1, "Timetable story: " + title, "IG story", "timetable")
    add(0, "Countdown story: tonight", "IG story", "countdown")
    add(0, "Reminder in the group chats", "Telegram", "", 17)
    add(-1, "Thank you / recap: " + title, "Instagram", "thanks")
    return out
}

// Artist side of the planner (ADR 0023): the run-up for your own release, one show, or a tour.
// kind: "release" (anchor = release day), "gig" (anchor = the show), "tour" (anchor = first date;
// dates = every date [{start, title, city}], each gets a "this week" post and a "tonight" story).
// Same shape and same squeeze as campaign(); stages already planned (same text) are skipped.
var ARTIST_KINDS = ["release", "gig", "tour"]
function artistCampaign(kind, night, dates, existing, now) {
    var start = night && night.startTime
    if (typeof start !== "number") return []
    var title = Ext.str(night.title) || (kind === "tour" ? "the tour" : kind === "release" ? "the release" : "the show"), out = [], have = {}
    ;(existing || []).forEach(function (p) { have[Ext.str(p.d && p.d.text)] = true })
    var left = typeof now === "number" ? daysBefore(now, start) : 1e9
    var k = left >= 30 ? 1 : Math.max(0, left - 0.5) / 30, seq = 0
    function add(t, text, channel, tpl, hour) {
        if (t > 0 && k < 1) t = Math.round(t * k)
        var at = new Date(start - t * DAY); at.setHours(hour !== undefined ? hour : (t <= 0 ? 12 : 18), 0, seq++ % 60, 0)
        if (!have[text]) { have[text] = true; out.push({ text: text, channel: channel, tpl: tpl, when: at.getTime(), done: false }) }
    }
    if (kind === "release") {
        add(28, "Announce the release: " + title, "Instagram", "release")
        add(21, "First single / teaser: " + title, "Instagram", "release")
        add(21, "Send it to radio, blogs and DJs: " + title, "Email", "", 10)
        add(14, "Pre-save / pre-order link: " + title, "IG story", "release")
        add(14, "Newsletter: " + title, "Newsletter", "", 10)
        add(7, "Artwork and tracklist: " + title, "Instagram", "release")
        add(2, "Snippet story: " + title, "IG story", "release")
        add(0, "Out now: " + title, "Instagram", "outnow", 10)
        add(0, "Out now in the group chats", "Telegram", "", 13)
        add(-3, "Thank you for listening: " + title, "Instagram", "athanks")
        add(-7, "Share plays, reviews and playlists: " + title, "IG story", "")
        return out
    }
    if (kind === "tour") {
        var ds = (dates || []).filter(function (x) { return x && typeof x.start === "number" && x.start >= start - DAY }).sort(function (a, b) { return a.start - b.start })
        if (!ds.length) ds = [{ start: start, title: night.title, city: "" }]
        add(30, "Announce the tour", "Instagram", "tour")
        add(28, "Send the dates to press and your agent", "Email", "", 10)
        add(21, "Newsletter: tour dates", "Newsletter", "", 10)
        add(7, "Tour dates story", "IG story", "tour")
        ds.forEach(function (x) {
            var d = daysBefore(start, x.start), label = Ext.str(x.city) || Ext.str(x.venue) || Ext.str(x.title) || "the show"
            add(3 - d, "This week: " + label, "Instagram", "gig")
            add(-d, "Tonight: " + label, "IG story", "gig")
        })
        add(-daysBefore(start, ds[ds.length - 1].start) - 1, "Thank you / tour recap", "Instagram", "athanks")
        return out
    }
    add(14, "Playing at: " + title, "Instagram", "gig")
    add(7, "Share the promoter's post: " + title, "IG story", "")
    add(1, "Tomorrow: " + title, "IG story", "gig")
    add(0, "Tonight: " + title, "IG story", "gig")
    add(-1, "Thank you: " + title, "Instagram", "athanks")
    return out
}

// Which asset template goes with a post: its own tpl, else guessed from the words.
var TPL_WORDS = [["announce", /^announce|save the date|poster/i], ["lineup", /line-?up/i], ["artist", /^artist/i],
                 ["timetable", /timetable|set times|hor[áa]rio/i], ["countdown", /countdown|tonight|hoje/i],
                 ["tickets", /ticket|bilhete/i], ["thanks", /thank|recap|obrigad/i]]
function tplOf(d) {
    d = d || {}
    if (d.tpl !== undefined) return TEMPLATES[d.tpl] ? d.tpl : ""
    var t = Ext.str(d.text)
    for (var i = 0; i < TPL_WORDS.length; i++) if (TPL_WORDS[i][1].test(t)) return TPL_WORDS[i][0]
    return ""
}
// The artist a card is for ("Artist card: X" → "X").
function artistOf(d) { var m = /^artist card:\s*(.+)$/i.exec(Ext.str(d && d.text)); return m ? m[1].trim() : "" }

// Where a post sits in the run-up: phases of a campaign, by days before the show.
var PHASES = [
    { k: "early",    l: "Get it out there", from: 1e9, to: 15 },
    { k: "build",    l: "Build the hype",   from: 14,  to: 6 },
    { k: "week",     l: "Show week",        from: 5,   to: 1 },
    { k: "day",      l: "Show day",         from: 0,   to: 0 },
    { k: "after",    l: "After",            from: -1,  to: -1e9 },
    { k: "undated",  l: "No date yet",      from: null, to: null }
]
function daysBefore(when, start) {
    var a = new Date(when), b = new Date(start)
    return Math.round((new Date(b.getFullYear(), b.getMonth(), b.getDate()) - new Date(a.getFullYear(), a.getMonth(), a.getDate())) / DAY)
}
function phaseOf(when, start) {
    if (typeof when !== "number" || typeof start !== "number") return "undated"
    var t = daysBefore(when, start)
    for (var i = 0; i < PHASES.length - 1; i++) if (t <= PHASES[i].from && t >= PHASES[i].to) return PHASES[i].k
    return "after"
}
// "T-14", "show day", "T+1"
function tLabel(when, start) {
    if (typeof when !== "number" || typeof start !== "number") return ""
    var t = daysBefore(when, start)
    return t === 0 ? "show day" : t > 0 ? "T-" + t : "T+" + (-t)
}
// Group posts [{id, d}] into phases, in order, empty phases left out.
function byPhase(posts, start) {
    var g = {}
    ;(posts || []).forEach(function (p) { var k = phaseOf(Ext.num(p.d.when), start); (g[k] = g[k] || []).push(p) })
    return PHASES.filter(function (ph) { return g[ph.k] }).map(function (ph) {
        var xs = g[ph.k].slice().sort(function (a, b) { return (Ext.num(a.d.when) || 9e15) - (Ext.num(b.d.when) || 9e15) })
        return { k: ph.k, l: ph.l, posts: xs }
    })
}
// { total, done, late, next }: late = not posted and its time has passed; next = the first one still to do.
function stats(posts, now) {
    var out = { total: 0, done: 0, late: 0, next: null }
    ;(posts || []).forEach(function (p) {
        out.total++
        var w = Ext.num(p.d.when)
        if (p.d.done === true) { out.done++; return }
        if (w !== null && w < now) out.late++
        if (w !== null && w >= now && (!out.next || w < Ext.num(out.next.d.when))) out.next = p
    })
    return out
}
// A post's state: "done", "late", "soon" (in the next 24 h), "todo".
function stateOf(p, now) {
    var w = Ext.num(p && p.d && p.d.when)
    if (p.d.done === true) return "done"
    if (w !== null && w < now) return "late"
    if (w !== null && w < now + DAY) return "soon"
    return "todo"
}

// A caption to paste with the image, in the language of the image. Plain text, no hashtags spam:
// the event, when, where, who, and one line of what to do next.
var CAP = {
    en: { announce: "Save the date.", lineup: "The line-up.", artist: "On the bill: %a.", timetable: "Set times for tomorrow.",
          countdown: "Tonight.", tickets: { onsale: "Tickets are on sale.", last: "Last tickets.", soldout: "Sold out. Thank you.", free: "Free entry." },
          thanks: "Thank you to everyone who came.", link: "Link in bio.", with_: "With", at: "at" },
    pt: { announce: "Guarda a data.", lineup: "O cartaz.", artist: "No cartaz: %a.", timetable: "Os horários para amanhã.",
          countdown: "É hoje.", tickets: { onsale: "Os bilhetes já estão à venda.", last: "Últimos bilhetes.", soldout: "Esgotado. Obrigada.", free: "Entrada livre." },
          thanks: "Obrigada a toda a gente que veio.", link: "Link na bio.", with_: "Com", at: "em" }
}
var ACAP = {
    en: { tour: "Tour dates.", gig: "Playing at %t.", release: "New %k: %t.", outnow: "%t is out now.", mix: "New mix: %t.",
          booking: "Bookings open. Free dates:", athanks: "Thank you.", listen: "Link in bio.", book: "Bookings: DM or email.",
          kinds: { single: "single", ep: "EP", album: "album", mixtape: "mixtape" }, out: "Out %d." },
    pt: { tour: "As datas.", gig: "A tocar em %t.", release: "%k: %t.", outnow: "%t já saiu.", mix: "Mix nova: %t.",
          booking: "Datas disponíveis:", athanks: "Obrigada.", listen: "Link na bio.", book: "Marcações: DM ou email.",
          kinds: { single: "Novo single", ep: "Novo EP", album: "Novo álbum", mixtape: "Nova mixtape" }, out: "Sai a %d." }
}
function captionArtist(tpl, f) {
    var c = ACAP[f.lang] || ACAP.en, title = Ext.str(f.title).trim(), venue = Ext.str(f.venue).trim(), me = Ext.str(f.me).trim()
    var dates = (f.dates || []).filter(function (x) { return x && typeof x.start === "number" }).slice().sort(function (a, b) { return a.start - b.start })
    var low = function (s) { return s.replace(/\b([A-ZÁÉÍÓÚÂÊÔÃÕÇ]{3,})\b/g, function (w) { return w.charAt(0) + w.slice(1).toLowerCase() }) }
    var kind = c.kinds[f.kind] || c.kinds.ep
    var head = (c[tpl] || c.athanks).replace("%t", title || venue || "…").replace("%k", kind)
    if (f.lang === "pt" && tpl === "release") head = head.charAt(0).toUpperCase() + head.slice(1)
    var lines = [head, ""]
    if (tpl === "tour" || tpl === "booking") dates.forEach(function (x) { lines.push(low(dayMonth(x.start, f.lang)) + "  " + [Ext.str(x.city).trim(), Ext.str(x.venue).trim()].filter(function (y) { return !!y }).join(", ")) })
    if (tpl === "gig") { var wl = typeof f.start === "number" ? low(whenLine(f.start, f.end, f.lang)) : ""; var ww = [wl, title ? venue : "", Ext.str(f.city).trim()].filter(function (x) { return !!x }).join(" · "); if (ww) lines.push(ww) }
    if (tpl === "release" && typeof f.start === "number") lines.push(c.out.replace("%d", low(dayMonth(f.start, f.lang))))
    if (tpl === "athanks" && (title || venue)) lines.push([title, venue].filter(function (x) { return !!x }).join(", "))
    if (Ext.str(f.extra).trim()) lines.push(Ext.str(f.extra).trim())
    lines.push("")
    lines.push(tpl === "booking" ? c.book : tpl === "athanks" ? "" : c.listen)
    if (me) lines.push("— " + me)
    return lines.join("\n").replace(/\n{3,}/g, "\n\n").trim()
}
function caption(tpl, f) {
    f = f || {}
    if (ARTIST_TEMPLATES[tpl]) return captionArtist(tpl, f)
    var c = CAP[f.lang] || CAP.en, title = Ext.str(f.title).trim(), venue = Ext.str(f.venue).trim()
    var names = (f.lineup || []).map(function (b) { return Ext.str(b.name).trim() }).filter(function (x) { return !!x })
    var when = typeof f.start === "number" ? whenLine(f.start, f.end, f.lang).replace(/\b([A-ZÁÉÍÓÚÂÊÔÃÕÇ]{3,})\b/g, function (w) { return w.charAt(0) + w.slice(1).toLowerCase() }) : ""
    var head = tpl === "artist" ? c.artist.replace("%a", Ext.str(f.artist).trim() || "…")
             : tpl === "tickets" ? (c.tickets[f.ticket] || c.tickets.onsale) : (c[tpl] || c.announce)
    var lines = [head, ""]
    if (title) lines.push(title)
    var whereWhen = [when, venue].filter(function (x) { return !!x }).join(" · ")
    if (whereWhen) lines.push(whereWhen)
    if (tpl === "timetable") {
        ;(f.lineup || []).forEach(function (b) { if (Ext.str(b.name).trim()) lines.push((Ext.str(b.set).trim() ? Ext.str(b.set).trim() + "  " : "") + Ext.str(b.name).trim()) })
    } else if (names.length && tpl !== "artist") lines.push(c.with_ + " " + names.join(", "))
    if (tpl === "tickets" && Ext.str(f.price).trim()) lines.push(Ext.str(f.price).trim())
    if (Ext.str(f.extra).trim()) lines.push(Ext.str(f.extra).trim())
    if (tpl !== "thanks" && !(tpl === "tickets" && f.ticket === "soldout")) { lines.push(""); lines.push(c.link) }
    return lines.join("\n").replace(/\n{3,}/g, "\n\n").trim()
}
