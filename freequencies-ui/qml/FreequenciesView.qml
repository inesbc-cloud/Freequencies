// Freequencies — a fork of Scala's calendar view (scala-ui/qml/CalendarView.qml, see ../UPSTREAM.md),
// grown into the coordination tool for Lisbon's independent culture one issue at a time
// (docs/issues/). Everything below that isn't marked Freequencies is Scala's code, kept close to
// upstream so fixes can be pulled across.
//
// Scala calendar — pure-QML view over the `scala` core module.
//
// Rewritten from scratch to render correctly on the Logos design system that
// Basecamp bundles (Perun's view is the reference): only LogosText + LogosButton
// (the safe component baseline), Theme.palette.* / Theme.spacing.* tokens, and
// NUMERIC font.pixelSize (Theme.typography.<size> tokens don't exist on the
// bundled DS — that was the old view's invisible text). Inputs use plain
// TextField styled with tokens. Feature parity with the Android app: month grid,
// per-day events, event create/edit/delete, calendar create/join/share.
//
// The core is reached with a synchronous logos.callModule shim; returns come back
// DOUBLE-JSON-encoded, so `j()` unwraps up to twice.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import QtCore

import Logos.Theme
import Logos.Controls
import "fq"   // Freequencies: tokens, components, sections, views (one file each)
import "fq/views"
import "fq/popups"
import "fq/lib/nights.js" as Nights
import "fq/lib/details.js" as Details
import "fq/lib/funding.js" as Funding
import "fq/lib/production.js" as Production
import "fq/lib/promo.js" as Promo
import "fq/lib/lineup.js" as Lineup
import "fq/lib/listings.js" as Listings
import "fq/lib/deal.js" as Deal
import "fq/lib/network.js" as Network
import "fq/lib/legal.js" as Legal
import "fq/lib/colour.js" as Colour
import "fq/lib/ext.js" as Ext
import "fq/lib/tags.js" as Tags
import "fq/lib/poster.js" as Poster
import "fq/lib/checklist.js" as Checklist
import "fq/lib/forms.js" as Forms
import "fq/lib/publiccopy.js" as Pub
import "fq/lib/duplicate.js" as Dup
import "fq/lib/filters.js" as Filters
import "fq/lib/clashes.js" as Clashes
import "fq/lib/weather.js" as Weather
import "fq/lib/alerts.js" as Alerts
import "fq/lib/privacy.js" as Privacy
import "fq/lib/invites.js" as Invites
import "fq/lib/mine.js" as Mine
import "templates.js" as Tpl

Item {
    id: root
    width: 900
    height: 640

    // ── core bridge ──────────────────────────────────────────────────────────
    property bool ready: false
    // RULE (vpavlin): no blocking cross-module calls in a view. Every call goes through callVia:
    // logos.callModuleAsync when the host has it, else the old blocking callModule DEFERRED to the
    // next event-loop turn (never inside the caller's handler). Callbacks get the raw result.
    readonly property int callTimeoutMs: 20000
    function hasBridge() {
        return typeof logos !== "undefined" && logos !== null
            && (typeof logos.callModuleAsync === "function" || typeof logos.callModule === "function")
    }
    function _deliver(cb, raw) {
        if (!cb) return
        try { cb(raw === undefined || raw === null ? "" : raw) }
        catch (e) { console.warn("scala view: callback error: " + e) }
    }
    function callVia(module, method, args, cb) {
        var a = args || []
        if (typeof logos === "undefined" || logos === null) { Qt.callLater(function () { root._deliver(cb, "") }); return }
        if (typeof logos.callModuleAsync === "function") {
            try { logos.callModuleAsync(module, method, a, function (res) { root._deliver(cb, res) }, root.callTimeoutMs) }
            catch (e) { console.warn("scala view: callModuleAsync threw: " + e); Qt.callLater(function () { root._deliver(cb, "") }) }
            return
        }
        Qt.callLater(function () {
            var raw = ""
            try { raw = (typeof logos.callModule === "function") ? logos.callModule(module, method, a) : "" } catch (e) { raw = "" }
            root._deliver(cb, raw)
        })
    }
    function coreAsync(method, args, cb) { root.callVia("scala", method, args, cb) }
    function loamAsync(method, args, cb) { root.callVia("loam_core", method, args, cb) }
    // Basecamp hands string results to QML JSON-quoted; strip one layer of quotes.
    function unq(raw) { return String(raw === undefined || raw === null ? "" : raw).replace(/^"|"$/g, "") }
    // Core/view version guard: core + view are SEPARATE Basecamp packages, so a stale core can run
    // under a fresh view — silently signing with the wrong key while the view shows loam identities.
    // Detect it (old cores lack coreVersion() → "" → stale) and warn loudly instead of failing quietly.
    property bool coreOutOfDate: false
    property string coreVer: ""
    readonly property string minCore: "0.11.0"   // first core with Loam HD identities + invite tickets (ADR 0022)
    // Comments (ADR 0024) need a core with postExt/deleteExt; an older core just doesn't offer them.
    readonly property bool coreHasComments: root.coreVer !== "" && !root.verLt(root.coreVer, "0.12.0")
    function verLt(a, b) {
        var pa = String(a).split("."), pb = String(b).split(".")
        for (var i = 0; i < 3; i++) { var x = parseInt(pa[i] || "0"), y = parseInt(pb[i] || "0"); if (x !== y) return x < y }
        return false
    }
    function checkCoreVersion() {
        root.coreAsync("coreVersion", [], function (r) {
            root.coreVer = root.unq(r)
            root.coreOutOfDate = (root.coreVer === "" || root.verLt(root.coreVer, root.minCore))
        })
    }
    function j(raw, fallback) {
        var v = raw
        for (var i = 0; i < 3 && typeof v === "string"; i++) {
            var t = v.trim()
            if (t === "") return fallback
            try { v = JSON.parse(t) } catch (e) { return (i === 0 ? fallback : v) }
        }
        return (v === undefined || v === null) ? fallback : v
    }
    // Identity SERVICE lives in loam_core (loam ADR 0004) — the panel talks to it directly (loamAsync).

    // ── identities (loam_core service; UI is ours) ─────────────────────────────
    property var identities: []            // [{id,kind,label,address,pubHex}]
    property string defaultIdentityId: "device"
    property string renameTargetId: ""      // soft identity being renamed (idRenamePopup)
    property string idRemoveId: ""          // identity pending removal (idRemovePopup) + its meta for the warning
    property string idRemoveKind: ""
    property string idRemoveLabel: ""
    property string idRemoveAddr: ""
    // Defer the model assignment to the next event-loop tick. This is called from inside identity
    // Repeater delegates' onClicked (set-default / remove); assigning root.identities synchronously
    // there rebuilds that Repeater and destroys the very delegate whose handler is still on the stack
    // → "Object destroyed while a QML signal handler is in progress" → Aborted. Reads stay sync; only
    // the assign is deferred, so any caller (delegate or not) is crash-safe.
    // ── Loam HD identities (ADR 0022) ─────────────────────────────────────────
    // hd = loam_core.hdStatus {exists, unlocked, mainAddress}; when a root exists, new/joined calendars
    // offer "Appear as: a new identity just for this calendar / my main identity".
    // hdSign = scala core hdState {pending, error}: writes waiting for Loam (locked / no root).
    property var hd: ({ exists: false, unlocked: false })
    property var hdSign: ({ pending: 0, error: "" })
    function refreshHd() {
        root.loamAsync("hdStatus", [], function (r) { var s = root.j(r, null); if (s && typeof s === "object" && !s.error) root.hd = s })
        root.coreAsync("hdState", [], function (r) { var s = root.j(r, null); if (s && typeof s === "object") root.hdSign = s })
    }
    function hdSignMessage() {
        var n = root.hdSign.pending || 0, e = root.hdSign.error || ""
        var what = n + " change" + (n === 1 ? "" : "s") + " waiting to be signed"
        if (e === "locked") return "Unlock your identity in Loam — " + what + "."
        if (e === "no root") return "Set up your identity in Loam — " + what + "."
        return "Waiting for Loam (" + e + ") — " + what + "."
    }
    function bindingLabel(b) { return b === "loam:main" ? "My main identity" : (b === "loam:ctx" ? "An identity just for this calendar" : "") }

    function refreshIdentities() {
        root.refreshHd()
        root.loamAsync("listIdentities", [], function (r1) {
            var ids = root.j(r1, [])
            root.loamAsync("getDefaultIdentityId", [], function (r2) {
                var def = root.j(r2, "device")
                Qt.callLater(function () { root.identities = ids; root.defaultIdentityId = def })
            })
        })
    }
    function identityLabel(id) {
        for (var i = 0; i < identities.length; i++) if (identities[i].id === id) return identities[i].label
        return id
    }
    // Which identity signs my events on calId → root.calSetIdentity (async; the settings popup shows
    // the default until the answer arrives, and ignores it if another calendar was opened meanwhile).
    function loadCalendarIdentity(calId) {
        root.calSetIdentity = root.defaultIdentityId
        root.loamAsync("identityForContainer", [calId], function (r) {
            var m = root.j(r, null)
            if (root.setCalId === calId) root.calSetIdentity = (m && m.id) ? m.id : root.defaultIdentityId
        })
    }
    // Identity meta (from the loaded list) whose address signs THIS calendar for me. calAddr[calId]
    // is the bound authoring address; falls back to the default identity when the calendar is unbound.
    function identityByAddr(addr) {
        if (!addr) return null
        for (var i = 0; i < identities.length; i++) if (identities[i].address === addr) return identities[i]
        return null
    }
    function calSigner(calId) { return identityByAddr(root.calAddr[calId] || "") }
    // True if authoring on this calendar goes through a Keycard (every write needs a card tap).
    function calIsKeycard(calId) { var m = calSigner(calId); return !!m && m.kind === "keycard" }
    // How many calendars this identity currently signs (by address) — drives the "removing this
    // orphans N calendars" warning, mirroring the fold's owner/binding resolution.
    function identitySignsCount(addr) {
        if (!addr) return 0
        var n = 0
        for (var i = 0; i < calendars.length; i++) if ((root.calAddr[calendars[i].id] || "") === addr) n++
        return n
    }

    // ── keycard authoring (scala ADR 0017) — poll the core snapshot; drive the overlay ─────────
    // A write on a keycard-owned calendar (or an enrol) signs asynchronously in loam via a card tap;
    // scala reports progress through keycardState(). We poll it fast and show a "hold your Keycard"
    // overlay while pending, an error on failure, and refresh on success.
    property var kc: ({ active: false })
    property string kcLastRef: ""
    property bool kcPollBusy: false
    function pollKeycard() {
        if (!root.ready || root.kcPollBusy) return
        root.kcPollBusy = true
        root.coreAsync("keycardState", [], function (r) { root.kcPollBusy = false; root.applyKeycardState(root.j(r, { active: false })) })
    }
    function applyKeycardState(s) {
        var prevPhase = root.kc.phase, prevRef = root.kc.ref
        root.kc = s
        // Reopen while pending — BUT not for a ref the user already cancelled (Cancel sets kcLastRef),
        // else closing the overlay just re-opens it on the next tick = an inescapable trap.
        if (s.phase === "pending" && s.ref !== root.kcLastRef) { if (!keycardOverlay.visible) keycardOverlay.open() }
        else if (s.ref && (s.ref !== root.kcLastRef)) {          // a terminal result we haven't shown yet
            root.kcLastRef = s.ref
            if (s.phase === "done") { keycardOverlay.close(); root.refresh() }
            // "failed" → keep the overlay open showing the error (user closes it)
        }
    }

    // ── state ────────────────────────────────────────────────────────────────
    property var calendars: []          // [{id,name,color,encryptionKey,...}]
    property var events: []             // flat list across all calendars (Funding calendars excluded)
    property var fundingCals: []        // calendars holding the funding library (fq/lib/funding.js)
    property var fundingEvents: []
    property var networkEvents: []      // the Network anchor event(s) in the Lisboa calendar
    property var memberEvents: []       // the members anchor (invites + names, ADR 0017), hidden from views
    property date viewMonth: new Date()   // any date in the shown month
    property date selectedDay: new Date()
    property string filterCalId: ""      // "" = all calendars (single-focus filter)
    property var hiddenCals: ({})        // per-device show/hide: {calId: true} = hidden from combined views
    // Every calendar shows unless you untick it (calendars without Freequencies fields used to start
    // hidden, which made new calendars look empty).
    property var shownOthers: ({})
    readonly property var effHidden: root.hiddenCals
    function calHidden(id) { return !!root.effHidden[id] }
    function toggleCalVisible(id) {
        var h = {}; for (var k in root.hiddenCals) h[k] = root.hiddenCals[k]
        if (h[id]) delete h[id]; else h[id] = true
        root.hiddenCals = h   // reassign so bindings (monthOccurrences, day/week lists) re-evaluate
    }
    property string myIdentity: ""       // this device's identity (event author id)

    readonly property var fieldTypes: ["text","longtext","number","date","datetime","bool","url","enum","color"]

    readonly property var monthNames: Fq.lang === "pt" ? ["Janeiro","Fevereiro","Março","Abril","Maio","Junho","Julho","Agosto","Setembro","Outubro","Novembro","Dezembro"]
                                                        : ["January","February","March","April","May","June","July","August","September","October","November","December"]
    readonly property var weekDays: Fq.lang === "pt" ? ["Seg","Ter","Qua","Qui","Sex","Sáb","Dom"] : ["Mon","Tue","Wed","Thu","Fri","Sat","Sun"]

    // ── Freequencies tokens (fq/Fq.qml). Scala's colour names kept, so Scala's code reads the same. ──
    readonly property color cBase:    Fq.ground    // app background
    readonly property color cMantle:  Fq.mantle    // side panels
    readonly property color cCrust:   Fq.ink       // deepest / ink on lime
    readonly property color cSurface: Fq.surface   // cards / selected
    readonly property color cSurface2:Fq.surface2  // hover / borders
    readonly property color cOverlay: Fq.line      // hairlines
    readonly property color cText:    Fq.text
    readonly property color cSub:     Fq.sub
    readonly property color cFaint:   Fq.faint     // out-of-month / tertiary
    readonly property color cBlue:    Fq.lime      // primary (Scala's blue)
    readonly property color cYellow:  Fq.warn      // warnings
    readonly property color cGreen:   Fq.lime
    readonly property color cRed:     Fq.red
    readonly property color cMauve:   Fq.acid
    // Freequencies' own
    readonly property color cLime:    Fq.lime
    readonly property color cAcid:    Fq.acid
    readonly property color cSignal:  Fq.signal
    readonly property color cLine:    Fq.line

    Component.onCompleted: Qt.callLater(function () {
        root.loadWeatherCache()
        root.loadListingsCache()
        root.ready = root.hasBridge()
        Fq.opener = root.openLink
        if (root.ready) {
            root.checkCoreVersion()
            root.checkFqCore()
            root.coreAsync("getIdentity", [], function (r) { root.myIdentity = String(root.j(r, "")) })
            refresh()
        }
    })

    // Poll like kym's view does: listCalendars() self-drives the delivery bootstrap
    // in the core, so this keeps the node coming up + refreshes data. Also refreshes
    // the diagnostics while the Debug panel is open.
    // Every call is async now (callVia); refresh() coalesces, so a slow core can't pile polls up.
    Timer {
        interval: 6000; running: true; repeat: true
        onTriggered: {
            if (!root.ready) return
            root.refresh()
            root.computeSoon()
            if (diagPopup.visible) root.loadDiag()
        }
    }

    // Keycard progress needs a snappier poll than the 3s data refresh (a card tap resolves in a few
    // seconds and the overlay must appear/clear promptly).
    Timer {
        interval: 700; running: root.ready; repeat: true
        onTriggered: root.pollKeycard()
    }

    // ── data ─────────────────────────────────────────────────────────────────
    // One refresh in flight at a time; a request meanwhile runs once more after it (coalesced).
    property bool refreshBusy: false
    property bool refreshAgain: false
    property double refreshStartedAt: 0
    function refresh() {
        if (!root.ready) return
        if (root.refreshBusy && Date.now() - root.refreshStartedAt < 45000) { root.refreshAgain = true; return }
        root.refreshBusy = true; root.refreshStartedAt = Date.now()
        refreshIdentities()
        // The core aggregates everything the view needs into two calls — listCalendars carries each
        // calendar's authoring address (loam binding), listAllEvents every event tagged with calendarId.
        root.coreAsync("listCalendars", [], function (r1) {
            var cals = root.j(r1, [])
            var ca = {}
            for (var ci = 0; ci < cals.length; ci++) ca[cals[ci].id] = cals[ci].authorAddr || ""
            root.coreAsync("listAllEvents", [], function (r2) {
                var evs = root.j(r2, [])
                // Deferred apply: reassigning these models rebuilds the calendar/event Repeaters;
                // deferring keeps that off any in-flight signal handler's stack.
                Qt.callLater(function () {
                    // Funding calendars hold the funding library, not nights: kept apart from every
                    // calendar list and view, shown only in the Funding tab.
                    var fc = cals.filter(function (c) { return Funding.isFundingCal(c) }), fid = {}
                    for (var fi = 0; fi < fc.length; fi++) fid[fc[fi].id] = true
                    root.fundingCals = fc
                    root.fundingEvents = evs.filter(function (e) { return !!fid[e.calendarId] })
                    cals = cals.filter(function (c) { return !fid[c.id] })
                    evs = evs.filter(function (e) { return !fid[e.calendarId] })
                    // the Network anchor (in the Lisboa calendar) holds shared data; it isn't an event to show
                    root.networkEvents = evs.filter(function (e) { return e.fields && e.fields[Network.MARKER] === "anchor" })
                    evs = evs.filter(function (e) { return !(e.fields && e.fields[Network.MARKER] === "anchor") })
                    root.memberEvents = evs.filter(function (e) { return Invites.isAnchor(e) })
                    evs = evs.filter(function (e) { return !Invites.isAnchor(e) })
                    root.calendars = cals; root.calAddr = ca; root.scalaEvents = evs; root.events = evs.concat(root.listings)
                    root.refreshBusy = false
                    root.computeAlerts()
                    if (root.refreshAgain) { root.refreshAgain = false; root.refresh() }
                })
            })
        })
    }
    // Deterministic color derived from the calendar id — SAME on desktop + mobile,
    // so a calendar looks consistent across devices regardless of a stored color.
    readonly property var calPalette: Fq.swatch
    function calColor(calId) {
        if (!calId) return root.cBlue
        if (calId === Listings.LISTINGS_CAL) return Fq.listing      // public listings: their own colour
        var h = 0
        for (var i = 0; i < calId.length; i++) h = (h * 31 + calId.charCodeAt(i)) >>> 0
        return root.calPalette[h % root.calPalette.length]
    }
    function calName(calId) {
        for (var i = 0; i < calendars.length; i++) if (calendars[i].id === calId) return calendars[i].name
        return ""
    }
    // My own RSVP (ADR 0021) on an event, for the at-a-glance card marker.
    function myRsvpOf(ev) { if (!ev || !ev.rsvps) return ""; var me = root.addrFor(root.calById(ev.calendarId)); return (me && ev.rsvps[me]) || "" }
    function rsvpMark(ev) { var s = root.myRsvpOf(ev); return s === "going" ? "✓ " : (s === "maybe" ? "? " : "") }
    // An event's colour IS its calendar's colour — the calendar is the event's identity here.
    // (A Freequencies-style app maps a custom-field value to colour itself; scala shows the field
    // value as a badge but keeps the event the calendar's colour — no per-event override.)
    // Freequencies (#6): a night's colour follows "colour by" (status / type / venue / calendar);
    // events of other calendars keep their calendar's colour.
    property string colorBy: "status"
    readonly property var fqPalette: ({ hold: Fq.hold, confirmed: Fq.confirmed, cancelled: Fq.cancelled, faint: Fq.faint, swatch: Fq.swatch })
    function evColor(ev) {
        var cid = ev ? ev.calendarId : ""
        return Colour.nightColor(ev, root.colorBy, root.fqPalette, root.calColor(cid), Nights.isFreqCal(root.calById(cid)))
    }
    readonly property var venuesInUse: {
        var seen = {}, out = []
        for (var i = 0; i < root.events.length; i++) { var v = Nights.fieldOf(root.events[i], "venue").trim(); if (v && !seen[v.toLowerCase()]) { seen[v.toLowerCase()] = true; out.push(v) } }
        return out.sort()
    }
    readonly property var legend: Colour.legend(root.colorBy, root.fqPalette, root.venuesInUse, root.freqCals, root.calColor)
    // ── the open night (#8): shown in the right pane by fq/NightPanel.qml ─────────
    property var selectedNight: null      // the clicked occurrence
    // Its master event from the latest refresh (so the panel shows fresh data; null if it's gone).
    readonly property var selNight: root.selectedNight ? root.eventById(root.selectedNight.seriesId || root.selectedNight.id) : null
    // Nights open in the panel; events of other calendars in Scala's editor, as in Scala.
    function openNight(occ) {
        if (Listings.isListing(occ)) { listingPopup.openFor(occ); return }
        if (occ && Nights.isFreqCal(root.calById(occ.calendarId))) root.selectedNight = occ
        else root.openEditEvent(occ)
    }
    // ── Freequencies writes ─────────────────────────────────────────────────────
    // Scala replaces a whole event on every edit (last write wins per event), so a change is made on
    // the freshest copy, fetched right before saving: what someone else changed since our last
    // refresh is kept, not overwritten with our older copy.
    property bool nightSaving: false
    function editNight(night, mutate, okMsg) {
        if (!night || root.nightSaving) return
        root.nightSaving = true
        root.coreAsync("getEvent", [night.id], function (raw) {
            var fresh = root.j(raw, null)
            if (!fresh || typeof fresh !== "object" || fresh.id !== night.id) {
                root.nightSaving = false
                root.notify(Fq.t("Couldn't load the event to change it. It may have been deleted."), true); root.refresh(); return
            }
            var up = JSON.parse(JSON.stringify(fresh))
            delete up.seriesId; delete up.occ; delete up.ext; delete up.rsvps
            if (!up.calendarId) up.calendarId = night.calendarId
            up.fields = (up.fields && typeof up.fields === "object") ? up.fields : {}
            mutate(up)
            root.coreAsync("updateEvent", [JSON.stringify(up)], function (r) {
                root.nightSaving = false
                if (root.unq(r) === night.id || String(root.j(r, "")) === night.id) { if (okMsg) root.notify(okMsg); root.refresh() }
                else root.notify(Fq.t("Couldn't save the change. You may not have edit rights on this calendar."), true)
            })
        })
    }
    function setNightField(night, key, value) { root.editNight(night, function (up) { up.fields[key] = value }, "Saved") }
    // Post / delete one ext item on a night (Scala's postExt / deleteExt, core 0.12.0+). cb(ok).
    property bool extBusy: false
    function postItem(night, item, okMsg, cb) {
        if (!night || root.extBusy) return
        root.extBusy = true
        root.coreAsync("postExt", [night.calendarId, JSON.stringify(item)], function (r) {
            root.extBusy = false
            var res = root.j(r, {}), ok = !!(res && res.ok)
            if (ok) { if (okMsg) root.notify(okMsg); root.refresh() }
            else root.notify(Fq.t("Couldn't save") + (res && res.error ? ": " + res.error : Fq.t(". Only the person who added it can change it, and the ‘scala’ package must be 0.12.0+.")), true)
            if (cb) cb(ok, res)
        })
    }
    function deleteItem(night, id, okMsg, cb) {
        if (!night || !id) return
        root.coreAsync("deleteExt", [night.calendarId, id], function (r) {
            var res = root.j(r, {}), ok = !!(res && res.ok)
            if (ok) { if (okMsg) root.notify(okMsg); root.refresh() } else root.notify(Fq.t("Couldn't remove it. Only the person who added it, or an editor, can."), true)
            if (cb) cb(ok)
        })
    }
    // One value per night (tags, tickets, poster; ADR 0009): post a fresh item, then retire my older
    // ones of that kind (and, with same(), only those that match: e.g. one file's flag).
    function putLatest(night, kind, data, okMsg, same, cb) {
        if (!night) return
        var cal = root.calById(night.calendarId) || (root.fundingCal && root.fundingCal.id === night.calendarId ? root.fundingCal : null)
        var me = cal ? cal.authorAddr : ""
        var old = Ext.extOf(night, kind).filter(function (x) { return x.author === me && (!same || same(Ext.dataOf(x))) })
        root.postItem(night, Ext.item(kind, night.id, data, Ext.freshId(kind, night.id)), okMsg, function (ok) {
            if (ok) for (var i = 0; i < old.length; i++) root.coreAsync("deleteExt", [night.calendarId, old[i].id], function () {})
            if (cb) cb(ok)
        })
    }

    // ── Production (fq/lib/production.js, fq/views/ProductionView.qml) ──
    property string prodNightId: ""
    readonly property var prodNight: root.prodNightId ? root.eventById(root.prodNightId) : null
    property bool planBusy: false
    // Start a plan from a format: the plan item, then the template's rows (one ext item each).
    function createPlan(night, format) {
        var s = Production.seedPlan(format, Fq.t)
        if (!night || !s || root.planBusy) return
        root.planBusy = true
        root.putLatest(night, "prod-plan", s.plan, "", null, function (ok) {
            if (!ok) { root.planBusy = false; return }
            var left = s.rows.length
            if (!left) { root.planBusy = false; root.notify(Fq.t("Plan ready")); return }
            for (var i = 0; i < s.rows.length; i++) {
                var r = s.rows[i], id = Production.newRowId(r.table)
                var it = Ext.item("prod-row", night.id, Production.rowData(r.table, id, r.order, r.cells), "prod-row:" + Ext.rnd())
                root.coreAsync("postExt", [night.calendarId, JSON.stringify(it)], function () {
                    if (--left === 0) { root.planBusy = false; root.notify(Fq.t("Plan ready: ") + Fq.t(Production.FORMATS[format].label)); root.refresh() }
                })
            }
        })
    }
    function setPlan(night, plan, okMsg) { root.putLatest(night, "prod-plan", plan, okMsg || "Saved") }
    // Save a row (new when r is null): a new version; my own older versions of it are retired.
    function saveRow(night, table, r, cells, cb) {
        var plan = Production.planOf(night), def = Production.tableDef(plan, table)
        var c = Production.cleanCells(def, cells)
        if (c.error) { root.notify(c.error, true); return }
        var rowId = r ? r.row : Production.newRowId(table)
        var order = r ? r.order : (Production.rowsOf(night, table).length + 1) * 10
        root.putLatest(night, "prod-row", Production.rowData(table, rowId, order, c.cells), r ? "Saved" : "Added",
                       function (d) { return d.row === rowId }, cb)
    }
    function deleteRow(night, r, cb) {
        root.putLatest(night, "prod-row", Production.deletedRow(r), "Removed", function (d) { return d.row === r.row }, cb)
    }

    // ── Promo studio (fq/views/PromoView.qml): plan the campaign into the social planner ──
    property bool campaignBusy: false
    function openCampaign(night) { if (night) campaignView.pickedId = night.seriesId || night.id; root.section = "campaign" }
    // Promo has two sides (ADR 0023): Promoter (a night's campaign) and Artist (your own tour
    // dates, shows and releases). The side and your artist name are kept on this computer.
    Settings { id: promoSideStore; category: "freequencies-promo-side"; property string side: "promoter"; property string me: "" }
    readonly property string promoSide: promoSideStore.side === "artist" ? "artist" : "promoter"
    function setPromoSide(s) { promoSideStore.side = s === "artist" ? "artist" : "promoter" }
    readonly property string artistName: promoSideStore.me || root.myName()
    function setArtistName(n) { promoSideStore.me = n }
    // Upcoming events with you on the line-up (by your artist name): your dates.
    function myGigs(fromMs) {
        var me = root.artistName.trim().toLowerCase(); if (!me) return []
        return root.events.filter(function (n) { return n.startTime >= fromMs && String(n.id).indexOf("pub-") !== 0
            && Lineup.lineupOf(n).some(function (b) { return b.status !== "cancelled" && root.kithName(b).trim().toLowerCase() === me }) })
            .sort(function (a, b) { return a.startTime - b.startTime })
    }
    // Your bookings (with fee and status) on events with you on the line-up, for the Artist kit (ADR 0024).
    function myBookings(fromMs) {
        var me = root.artistName.trim().toLowerCase(), out = []; if (!me) return out
        root.events.forEach(function (n) {
            if (n.startTime < fromMs || String(n.id).indexOf("pub-") === 0) return
            Lineup.lineupOf(n).forEach(function (b) { if (root.kithName(b).trim().toLowerCase() === me)
                out.push({ id: n.id + ":" + b.id, start: n.startTime, title: n.title || "", venue: Nights.fieldOf(n, "venue") || n.location || "",
                           fee: b.fee, currency: b.currency || "EUR", status: b.status, nightId: n.id }) })
        })
        return out
    }
    function datesOf(ns) { return ns.map(function (n) { return { start: n.startTime, title: n.title || "", venue: Nights.fieldOf(n, "venue") || n.location || "", city: "" } }) }
    function planArtistCampaign(night, kind, show) {
        if (!night || root.campaignBusy) return
        var start = show || night.startTime
        // a tour's dates: the events after this one in the same calendar (four months), and any with you on the line-up
        var seen = {}, ns = root.myGigs(start - 86400000).concat(root.events.filter(function (n) { return n.calendarId === night.calendarId && n.startTime >= start - 3600000 && n.startTime < start + 120 * 86400000 }))
            .filter(function (n) { if (seen[n.id]) return false; seen[n.id] = true; return true })
        var posts = Promo.artistCampaign(kind, { title: night.title, startTime: start }, root.datesOf(ns), Checklist.postsOf(night), Date.now())
        root.postCampaign(night, posts)
    }
    function planCampaign(night, names, show) {   // show: the date to count back from (a series' next one)
        if (!night || root.campaignBusy) return
        root.postCampaign(night, Promo.campaign({ title: night.title, startTime: show || night.startTime }, names, Checklist.postsOf(night), Date.now()))
    }
    function postCampaign(night, posts) {
        if (!posts.length) { root.notify(Fq.t("The campaign is already in the planner.")); return }
        root.campaignBusy = true
        var left = posts.length
        for (var i = 0; i < posts.length; i++) {
            var it = Ext.item("post", night.id, posts[i], "post:" + Ext.rnd())
            root.coreAsync("postExt", [night.calendarId, JSON.stringify(it)], function () {
                if (--left === 0) { root.campaignBusy = false; root.notify(posts.length + Fq.t(" posts planned")); root.refresh() }
            })
        }
    }

    // ── Lisboa (fq/lib/listings.js): the shared community calendar, and public listings ──
    readonly property var communityCal: root.calendars.filter(function (c) { return Listings.isCommunityCal(c) })[0] || null
    property bool lisboaBusy: false
    // Once, by the organiser: "Lisboa", every collective's public events (anyone adds, edits their own).
    function setupLisboa() {
        if (root.lisboaBusy || root.communityCal) return
        root.lisboaBusy = true
        root.coreAsync("createCalendar", ["Lisboa", "#6ef600", root.appearArg(root.newCalAppear, root.createDefaultOwner)], function (r) {
            var id = root.unq(r) || String(root.j(r, "") || "")
            if (!id) { root.lisboaBusy = false; root.notify(Fq.t("Couldn't create the Lisboa calendar."), true); return }
            var meta = { schema: Listings.withField(Nights.adoptedSchema([]), Listings.communityField), open: true, collab: false,
                         description: "Lisbon's independent culture, from every collective using Freequencies. Add your public events; you edit your own." }
            root.coreAsync("updateCalendarMeta", [id, JSON.stringify(meta)], function () {
                root.lisboaBusy = false; root.notify(Fq.t("Lisboa calendar ready. Copy its join link so every install joins it.")); root.refresh()
            })
        })
    }
    // Public listings: every install fetches the official feeds itself, every hour, through the
    // freequencies_core module (views have no network). Kept on this computer, never in Scala.
    property var scalaEvents: []
    property var listings: []
    property var listingsStatus: ({})        // { at, count, error }
    readonly property var listingEvents: root.listings
    onListingsChanged: root.events = root.scalaEvents.concat(root.listings)
    Settings { id: listingsStore; category: "freequencies-listings"; property string cache: "" }
    function loadListingsCache() { try { var c = JSON.parse(listingsStore.cache || "[]"); if (Array.isArray(c)) root.listings = c } catch (e) {} }
    property bool listingsBusy: false
    function fetchListings() {
        if (root.listingsBusy) return
        root.listingsBusy = true
        var srcs = Listings.SOURCES, all = [], errs = [], left = srcs.length
        for (var i = 0; i < srcs.length; i++) (function (src) {
            root.callVia("freequencies_core", "fetchFeed", [src.id], function (r) {
                var res = root.j(r, {})
                if (res && res.ok && res.body) all = all.concat(Listings.parseIcs(res.body, src.label))
                else errs.push(src.label + ": " + ((res && res.error) || "the Freequencies Core module isn't installed"))
                if (--left === 0) {
                    root.listingsBusy = false
                    var now = Date.now()
                    if (all.length || !errs.length) {
                        all = all.filter(function (e) { return e.endTime > now - 86400000 }).sort(function (a, b) { return a.startTime - b.startTime })
                        root.listings = all; listingsStore.cache = JSON.stringify(all)
                    }
                    root.listingsStatus = { at: now, count: all.length, error: errs.join("; ") }
                }
            })
        })(srcs[i])
    }
    // Weather (fq/lib/weather.js): Open-Meteo through freequencies_core, per place (the venue's
    // coordinates from the Network directory, else Lisbon), cached on this computer for 3 hours.
    Settings { id: weatherStore; category: "freequencies-weather"; property string cache: "" }
    property var weather: ({})                // placeKey -> { at, hours } | { at, error }
    property var weatherBusy: ({})
    function loadWeatherCache() { try { var c = JSON.parse(weatherStore.cache || "{}"); if (c && typeof c === "object") root.weather = c } catch (e) {} }
    function venueEntryOf(night) {
        var v = Nights.fieldOf(night, "venue").trim().toLowerCase(); if (!v || !root.networkAnchor) return null
        return Network.list(root.networkAnchor, "venue").filter(function (x) { return Ext.str(x.d.name).trim().toLowerCase() === v })[0] || null
    }
    function placeOf(night) { var e = root.venueEntryOf(night), c = e ? Weather.coordsOf(e.d.coords) : null; return c ? { c: c, named: true } : { c: Weather.LISBON, named: false } }
    // The forecast summary for a night occurrence, or null; asks for a fetch when missing or stale.
    function weatherOf(occ, night) {
        if (!root.privacy.weather || !occ || !Weather.inRange(occ.startTime, occ.endTime, root.nowTick)) return null
        var p = root.placeOf(night || occ), key = Weather.placeKey(p.c), wx = root.weather[key]
        if ((!wx || root.nowTick - (wx.at || 0) > Weather.MAX_AGE_MS) && !root.weatherBusy[key]) Qt.callLater(function () { root.fetchWeather(p.c) })
        return wx && wx.hours ? { sum: Weather.forWindow(wx, occ.startTime, occ.endTime), at: wx.at, named: p.named } : (wx && wx.error ? { error: wx.error } : null)
    }
    // The calendar grid's day icons: Lisbon's forecast (one fetch for every day), within 16 days.
    function dayWeather(date) {
        if (!root.privacy.weather) return null
        var d = new Date(date); d.setHours(0, 0, 0, 0)
        var t = d.getTime(), now = root.nowTick
        if (t + 86400000 <= now || t >= now + Weather.HORIZON_DAYS * 86400000) return null
        var key = Weather.placeKey(Weather.LISBON), wx = root.weather[key]
        if ((!wx || now - (wx.at || 0) > Weather.MAX_AGE_MS) && !root.weatherBusy[key]) Qt.callLater(function () { root.fetchWeather(Weather.LISBON) })
        return wx && wx.hours ? Weather.dayOf(wx, t) : null
    }
    function fetchWeather(c) {
        var key = Weather.placeKey(c); if (root.weatherBusy[key] || !root.privacy.weather) return
        var b = {}; for (var k in root.weatherBusy) b[k] = root.weatherBusy[k]; b[key] = true; root.weatherBusy = b
        var q = Privacy.coarse(c)   // ADR 0021: about 1 km, never the exact door
        root.callVia("freequencies_core", "fetchWeather", [q.lat.toFixed(2), q.lon.toFixed(2)], function (r) {
            var res = root.j(r, {}), wx = res && res.ok ? Weather.parse(res.body, Date.now()) : null
            var w = {}, now = Date.now()
            for (var k2 in root.weather) if (root.weather[k2] && now - (root.weather[k2].at || 0) < 2 * 86400000) w[k2] = root.weather[k2]
            w[key] = wx || { at: now, error: (res && res.error) || "the Freequencies Core module (0.2.0+) isn't installed", hours: (root.weather[key] || {}).hours }
            root.weather = w
            try { weatherStore.cache = JSON.stringify(w) } catch (e) {}
            var b2 = {}; for (var k3 in root.weatherBusy) if (k3 !== key) b2[k3] = root.weatherBusy[k3]; root.weatherBusy = b2
        })
    }
    // ADR 0021: automatic updates only while "Update the Luma listings every hour" is on; "update now" always works
    Timer { interval: 3600000; repeat: true; running: root.ready && root.privacy.listings; onTriggered: root.fetchListings() }
    Timer { interval: 8000; repeat: false; running: root.ready && root.privacy.listings; onTriggered: root.fetchListings() }

    // ── Privacy (ADR 0021): what this computer asks other websites for; kept on this computer ──
    Settings { id: privacyStore; category: "freequencies-privacy"; property string prefs: "" }
    property var privacy: Privacy.prefs(privacyStore.prefs)
    property var shownImages: ({})            // web pictures the person chose to load (this run only)
    function setPrivacy(k, v) { var p = Privacy.prefs(privacyStore.prefs); p[k] = !!v; privacyStore.prefs = JSON.stringify(p); root.privacy = p }
    function showImage(u) { var s = {}; for (var k in root.shownImages) s[k] = true; s[String(u)] = true; root.shownImages = s }
    // A poster linked from another website that isn't loaded yet: its website's name, else "".
    function posterHeld(night) {
        var s = Poster.sourceOf(night)
        return s && s.src && !Privacy.imageAllowed(s.src, root.privacy, root.shownImages) ? (Privacy.hostOf(s.src) || "?") : ""
    }
    function desktopNotify(title, body, kind) {
        var n = Privacy.notifyText(root.privacy, title, body, kind)
        if (!root.privacy.notifyDetails) n = [Fq.t(n[0]), Fq.t(n[1])]
        root.callVia("freequencies_core", "notify", n, function () {})
    }
    // Join the built-in shared calendars this install doesn't have yet (once per run).
    property bool autoJoined: false
    function autoJoin() {
        if (root.autoJoined || !root.ready) return
        root.autoJoined = true
        var links = Listings.linksToJoin(Listings.JOIN_LINKS, root.calendars.concat(root.fundingCals))
        for (var i = 0; i < links.length; i++)
            root.coreAsync("handleShareLink", [links[i], root.appearArg(root.joinAppear, root.defaultIdentityId)], function () { root.refresh() })
    }
    Timer { interval: 20000; running: root.ready && !root.autoJoined; repeat: false; onTriggered: root.autoJoin() }
    function copyLisboaLinks() {
        var cs = [root.communityCal].filter(function (c) { return !!c }), out = [], left = cs.length
        for (var i = 0; i < cs.length; i++) (function (c) {
            root.coreAsync("generateShareLink", [c.id], function (r) {
                out.push(c.name + ": " + root.j(r, ""))
                if (--left === 0) root.copyText(out.join("\n"))
            })
        })(cs[i])
    }

    function setLang(l) { Fq.setLang(l) }     // the EN | PT switch (also used by the preview)

    // ── Network (fq/lib/network.js): shared venue directory, gear library, crew pool, polls ──
    readonly property var networkAnchor: root.communityCal ? Network.anchorOf(root.networkEvents, root.communityCal.id) : null
    property bool networkBusy: false
    function setupNetwork() {
        if (!root.communityCal || root.networkBusy) return
        root.networkBusy = true
        root.coreAsync("createEvent", [root.communityCal.id, JSON.stringify(Network.anchorEvent())], function () {
            root.networkBusy = false; root.notify(Fq.t("Network ready: everyone in Lisboa can now share venues, gear and crew.")); root.refresh()
        })
    }
    function postNet(kind, data, id, okMsg, cb) {
        var a = root.networkAnchor; if (!a) { root.notify(Fq.t("Set up the Network first."), true); return }
        root.postItem(a, Ext.item(kind, a.id, data, id || (kind + ":" + Ext.rnd())), okMsg || Fq.t("Shared"), cb)
    }
    function deleteNet(id, cb) { if (root.networkAnchor) root.deleteItem(root.networkAnchor, id, Fq.t("Removed"), cb) }
    // A vote on a poll (on an event or the network): the newest per person counts.
    // Availability polls (fq/lib/network.js availTally): my newest answer replaces my older ones.
    Settings { id: availStore; category: "freequencies-avail"; property string name: "" }
    property alias availName: availStore.name
    function answerAvail(ev, availId, ans) {
        root.putLatest(ev, "avail-ans", { avail: availId, name: root.availName, yes: ans.yes, maybe: ans.maybe }, "", function (d) { return d.avail === availId })
    }
    function vote(ev, pollId, choice) { root.putLatest(ev, "vote", { poll: pollId, choice: choice }, Fq.t("Voted"), function (d) { return d.poll === pollId }) }
    // My address on a calendar (who "me" is for votes and ownership).
    function meOn(ev) { var c = ev ? (root.calById(ev.calendarId) || null) : null; return c ? (c.authorAddr || "") : "" }
    // ── your own entries (ADR 0019): everything you added carries your address as its author, so
    // you can change or remove it yourself; organisers (editors) can also remove duplicates and spam.
    function calOfEv(ev) { return ev ? (root.calById(ev.calendarId) || (root.fundingCal && root.fundingCal.id === ev.calendarId ? root.fundingCal : null)) : null }
    function myAddrsOn(ev) {
        var c = root.calOfEv(ev)
        var a = [c ? (c.authorAddr || "") : "", c ? (root.calAddr[c.id] || "") : "", c ? root.addrFor(c) : "", root.myIdentity]
        return a.filter(function (x) { return !!x })
    }
    function isMineOn(ev, author) { return Mine.isMine(author, root.myAddrsOn(ev)) }
    function canModerate(ev) { return !!ev && root.isEditorOf(root.calOfEv(ev)) }
    function lookalikesOf(night) { return night ? Mine.lookalikes(night, root.freqNights) : [] }
    function selectNight(ev) { if (ev) root.selectedNight = { id: ev.id, seriesId: ev.seriesId || ev.id, occ: ev.startTime, calendarId: ev.calendarId, startTime: ev.startTime, endTime: ev.endTime } }
    function askDeleteNight(occ) {
        var ev = occ; if (occ && occ.seriesId) { var m = root.eventById(occ.seriesId); if (m) ev = m }
        if (!ev) return
        if (!root.canEditEvent(root.calById(ev.calendarId), ev)) { root.notify(Fq.t("Only the person who added this event, or an editor of its calendar, can delete it."), true); return }
        root.editingEvent = ev; root.editingOcc = null
        deleteEventPopup.open()
    }

    // ── Alerts (fq/lib/alerts.js, ADR 0015): what changed for me since I last looked, worked out on
    // this computer after each refresh; shown under the bell and, with freequencies_core 0.4.0+, as
    // desktop notifications. Nothing is sent anywhere.
    Settings { id: alertStore; category: "freequencies-alerts"; property string seen: ""; property string off: "{}"; property bool desktop: true; property double since: 0 }
    property var alertList: []
    property int alertUnread: 0
    property var alertsOff: { try { return JSON.parse(alertStore.off) || {} } catch (e) { return {} } }
    property alias alertsDesktop: alertStore.desktop
    property alias alertsSince: alertStore.since       // first run on this computer (the preview sets it)
    property alias alertsSeen: alertStore.seen
    property string fqCoreVer: ""            // freequencies_core's version ("" = not installed or older than 0.3)
    readonly property bool canDesktopNotify: root.fqCoreVer !== "" && !root.verLt(root.fqCoreVer, "0.4.0")
    function setAlertKind(k, on) { var o = {}; for (var x in root.alertsOff) o[x] = root.alertsOff[x]; if (on) delete o[k]; else o[k] = false; alertStore.off = JSON.stringify(o); root.computeAlerts() }
    function computeAlerts() {
        var now = Date.now(), seen = {}
        try { seen = alertStore.seen ? JSON.parse(alertStore.seen) : {} } catch (e) { seen = {} }
        if (!alertStore.since) alertStore.since = now
        // the first two minutes of a new install: whatever syncs in counts as already seen
        var first = now - alertStore.since < 120000
        var a = root.networkAnchor
        var list = Alerts.collect({ nights: root.freqNights.filter(function (e) { return !Listings.isListing(e) }), meOf: function (cid) { return root.calAddr[cid] || "" },
                                    anchor: a, anchorMe: a ? root.meOn(a) : "", now: now, kinds: root.alertsOff })
        var m = Alerts.merge(list, seen, now, first)
        alertStore.seen = JSON.stringify(m.seen)
        root.alertList = m.list; root.alertUnread = m.unread
        if (root.alertsDesktop && root.canDesktopNotify && m.fresh.length) {
            var few = root.privacy.notifyDetails ? m.fresh.slice(0, 3) : m.fresh.slice(0, 1)   // without details: one line, no names
            few.forEach(function (x) { root.desktopNotify(root.alertTitle(x), x.body || "", "alert") })
            if (m.fresh.length > few.length) root.desktopNotify(Fq.t("Freequencies"), Fq.t("and %1 more", [m.fresh.length - few.length]), "more")
        }
    }
    function alertTitle(x) { return Fq.t(x.title, x.targ || []) }
    function readAlerts() {
        var seen = {}; try { seen = alertStore.seen ? JSON.parse(alertStore.seen) : {} } catch (e) {}
        alertStore.seen = JSON.stringify(Alerts.readAll(seen)); root.computeAlerts()
    }
    function openAlert(x) {
        if (x.night) { var ev = root.eventById(x.night); if (ev) root.openOccurrence(ev) }
        else if (x.tab) { root.section = "network"; networkView.tab = x.tab }
    }
    readonly property bool canImportImages: root.fqCoreVer !== "" && !root.verLt(root.fqCoreVer, "0.6.0")
    readonly property bool canOpenLinks: root.fqCoreVer !== "" && !root.verLt(root.fqCoreVer, "0.5.0")
    // Open a web link (ADR 0019). Basecamp's views can't reliably reach the browser, so ask
    // freequencies_core (0.5.0+); with an older core, try Qt and also copy the link so it's never lost.
    function openLink(u) {
        var url = String(u || "").trim()
        if (!/^https?:\/\//i.test(url)) { if (/^[\w.-]+\.[a-z]{2,}(\/|$)/i.test(url)) url = "https://" + url; else { root.copyText(url, Fq.t("Not a web link. Copied it instead.")); return } }
        try { url = encodeURI(decodeURI(url)) } catch (e) { url = encodeURI(url) }
        var fallback = function () {
            var ok = false
            try { ok = Qt.openUrlExternally(url) } catch (e) { ok = false }
            root.copyText(url, ok ? Fq.t("Opening in your browser. The link is also copied, in case it doesn't open.") : Fq.t("Couldn't open the browser from here. Link copied: paste it in your browser."))
        }
        if (!root.canOpenLinks) { fallback(); return }
        // copied every time too: some Basecamp builds don't let a view reach the browser at all
        root.callVia("freequencies_core", "openLink", [url], function (r) { var res = root.j(r, {}); if (!(res && res.ok)) fallback(); else root.copyText(url, Fq.t("Opening in your browser. The link is also copied, in case it doesn't open.")) })
    }
    function checkFqCore() { root.callVia("freequencies_core", "coreVersion", [], function (r) { root.fqCoreVer = root.unq(r) }) }

    // ── Resources: inspections log and lessons learnt (fq/lib/legal.js) ──
    function logInspection(night, data, cb) {
        root.postItem(night, Ext.item("inspection", night.id, data, "inspection:" + Ext.rnd()), Fq.t("Inspection logged"), function (ok) {
            if (ok && data.share && root.networkAnchor)
                root.postNet("inspect-pattern", Legal.anonymised({ d: data, at: night.startTime }), "", Fq.t("Shared anonymously"))
            if (cb) cb(ok)
        })
    }
    function shareLesson(night, row) {
        var plan = Production.planOf(night), r = Legal.lessonFrom(row, plan ? Fq.t(Production.FORMATS[plan.format].label) : "")
        if (r.error) { root.notify(Fq.t(r.error), true); return }
        if (!root.networkAnchor) { root.notify(Fq.t("Lessons are shared through the Network: start it in the Network tab."), true); return }
        root.postNet("lesson", r.data, "", Fq.t("Shared with Lisboa"))
    }
    function openResources(tab, part) { root.section = "resources"; resourcesView.tab = tab || "legal"; if (part) resourcesView.part = part }

    // Deal calculator → budget lines (fq/lib/deal.js)
    function addDealToBudget(night, d, fill, artistName) {
        var lines = Deal.budgetLines(d, fill, "")
        var left = lines.length
        for (var i = 0; i < lines.length; i++) {
            var l = lines[i], label = (artistName && (i === 0 || l.label === "IVA on the fee") ? artistName + " · " : "") + Fq.t(l.label)
            var it = Ext.item("budget", night.id, { label: label, amount: l.amount, currency: "EUR", dir: l.dir }, "budget:" + Ext.rnd())
            root.coreAsync("postExt", [night.calendarId, JSON.stringify(it)], function () { if (--left === 0) { root.notify(Fq.t("Added to the budget")); root.refresh() } })
        }
    }

    // ── sections of the app: home · calendar (month/week/…/venues/analytics/funding) · production ──
    property string section: "home"
    property bool showFilters: false          // the calendar's filter and colour rows, folded by default
    readonly property string group: section === "calendar" || section === "production" || section === "reports" ? "events"
                                  : section === "network" || section === "resources" ? "community"
                                  : section === "campaign" || section === "artistkit" ? "promo" : section
    function showCalendar(mode) { root.section = "calendar"; if (mode) root.calMode = mode }
    function openOccurrence(occ) {
        if (!occ) return
        root.section = "calendar"
        var d = new Date(occ.startTime); root.selectedDay = d; root.viewMonth = d
        root.openNight(occ)
    }
    function openProduction(night) { root.prodNightId = night ? (night.seriesId || night.id) : root.prodNightId; root.section = "production" }
    readonly property var freqNights: { var ids = {}; for (var i = 0; i < root.freqCals.length; i++) ids[root.freqCals[i].id] = true
                                        return root.events.filter(function (e) { return !!ids[e.calendarId] }) }
    readonly property var allTags: Tags.allTags(root.freqNights)
    property double nowTick: Date.now()                    // re-evaluates deadlines once a minute
    Timer { interval: 60000; repeat: true; running: true; onTriggered: root.nowTick = Date.now() }
    function bookingColor(st) { return st === "confirmed" ? Fq.confirmed : st === "cancelled" ? Fq.cancelled : Fq.hold }
    // ── Kith (the `kith` core module, ADR 0004): every book's contacts, read when a picker opens ──
    property var kithArtists: []             // [{bookId, id, name}]
    property string kithState: ""            // "" | "loading" | "ok" | "none" | "missing"
    function loadKith() {
        if (root.kithState === "loading") return
        root.kithState = "loading"
        root.callVia("kith", "listBooks", [], function (rb) {
            var books = root.j(rb, null)
            if (!Array.isArray(books)) { root.kithState = "missing"; return }
            if (books.length === 0) { root.kithArtists = []; root.kithState = "none"; return }
            var acc = [], left = books.length
            for (var i = 0; i < books.length; i++) (function (book) {
                var bid = String((book && book.id) || "")
                root.callVia("kith", "listContacts", [bid], function (rc) {
                    var cs = root.j(rc, [])
                    if (Array.isArray(cs)) for (var k = 0; k < cs.length; k++) {
                        var c = cs[k], nm = (c && c.name && typeof c.name === "object" && typeof c.name.display === "string") ? c.name.display.trim() : ""
                        if (nm && c.id) acc.push({ bookId: bid, id: String(c.id), name: nm })
                    }
                    if (--left === 0) { acc.sort(function (a, b) { return a.name.localeCompare(b.name) }); root.kithArtists = acc; root.kithState = "ok" }
                })
            })(books[i])
        })
    }
    // ── WhisperBox (the `whisperbox_core` module, ADR 0005): forms on nights (#20) ──
    function wb(method, args, cb) { root.callVia("whisperbox_core", method, args, cb) }
    property var wbForms: ({})              // formId -> form (title, questions…)
    property var wbSummaries: ({})          // formId -> formSummary (counts only for forms I can read)
    property string wbState: ""             // "" | "loading" | "ok" | "missing"
    function loadWb() {
        if (root.wbState === "loading") return
        root.wbState = "loading"
        root.wb("snapshot", [], function (r) {
            var snap = root.j(r, null)
            if (!snap || typeof snap !== "object" || !snap.state || typeof snap.state !== "object") { root.wbState = "missing"; return }
            root.wbForms = (snap.state.forms && typeof snap.state.forms === "object") ? snap.state.forms : {}
            root.wbState = "ok"
            var fs = Forms.formsOf(root.selNight)
            for (var i = 0; i < fs.length; i++) (function (fid) {
                root.wb("formSummary", [fid], function (r2) {
                    var sm = root.j(r2, null)
                    if (!sm || typeof sm !== "object" || sm.ok !== true) return
                    var m = {}; for (var k in root.wbSummaries) m[k] = root.wbSummaries[k]
                    m[fid] = sm; root.wbSummaries = m
                })
            })(fs[i].formId)
        })
    }
    Timer { interval: 15000; repeat: true; running: !!root.selNight && Forms.formsOf(root.selNight).length > 0; onTriggered: root.loadWb() }
    property bool formBusy: false
    // A form from WhisperBox's shared templates (templates.js, the same as Android's), titled for the night.
    function addForm(night, occ, purpose, cb) {
        if (!night || root.formBusy) return
        var when = Fq.fmtDate(new Date((occ || night).startTime), "d MMM")
        var def = Tpl.template(purpose, { title: Forms.purposeLabel(purpose) + ": " + (night.title || Fq.t("our event")) + " (" + when + ")" })
        root.formBusy = true
        root.wb("createForm", [JSON.stringify(def)], function (r) {
            var res = root.j(r, {})
            if (!res || !res.ok || !res.formId) { root.formBusy = false; root.notify(Fq.t("Couldn't create the form") + (res && res.error ? ": " + res.error : Fq.t(". Is the ‘whisperbox_core’ package installed?")), true); if (cb) cb(false); return }
            var fid = String(res.formId)
            root.wb("shareUri", [fid], function (r2) {
                var su = root.j(r2, {}), uri = (su && su.ok && su.uri) ? String(su.uri) : ""
                root.formBusy = false
                root.postItem(night, Ext.item("form", night.id, { formId: fid, uri: uri, purpose: purpose, title: def.title }, fid),
                              "Form created. Copy its link to share it.", function (ok) { if (ok) root.loadWb(); if (cb) cb(ok) })
            })
        })
    }
    function copyText(t, msg) { fqClip.text = t; fqClip.selectAll(); fqClip.copy(); root.notify(msg || Fq.t("Link copied")) }
    TextEdit { id: fqClip; visible: false }
    // ── public copies (#21, ADR 0008): after every refresh, bring each published night's copy up to
    // date (fq/lib/publiccopy.js, identical to Android's). Only owners/editors of the public calendar write.
    function isPublicTarget(calId) { var c = root.calById(calId); return !!c && !Nights.isFreqCal(c) }
    readonly property var publicTargets: root.calendars.filter(function (c) { return !Nights.isFreqCal(c) && Nights.isEditorOf(c) && c.open === false })
    property var mirrorBlocked: ({})
    property var lastWritten: ({})
    property bool mirroring: false
    property bool putMissing: false          // scala core older than 0.12.4: no putEvent
    onEventsChanged: Qt.callLater(root.runMirror)
    function runMirror() {
        if (root.mirroring || root.putMissing) return
        var plan = Pub.mirrorPlan(root.freqNights, root.events, root.isPublicTarget), blocked = {}, todo = []
        for (var i = 0; i < plan.length; i++) {
            var w = plan[i]
            if (!Nights.isEditorOf(root.calById(w.calendarId))) { blocked[w.nightId] = true; continue }
            var sig = JSON.stringify(Pub.copyToEvent(w.copy))
            if (root.lastWritten[w.id + "@" + w.calendarId] !== sig) todo.push({ w: w, sig: sig })
        }
        root.mirrorBlocked = blocked
        if (!todo.length) return
        root.mirroring = true
        var left = todo.length
        for (var t = 0; t < todo.length; t++) (function (job) {
            root.coreAsync("putEvent", [job.w.calendarId, job.w.id, JSON.stringify(Pub.copyToEvent(job.w.copy))], function (r) {
                if (r === "" || r === undefined || r === null) root.putMissing = true
                if (root.unq(r) === job.w.id || String(root.j(r, "")) === job.w.id) {
                    var m = {}; for (var k in root.lastWritten) m[k] = root.lastWritten[k]; m[job.w.id + "@" + job.w.calendarId] = job.sig; root.lastWritten = m
                }
                if (--left === 0) { root.mirroring = false; root.refresh() }
            })
        })(todo[t])
    }
    function newPublicCalendar(night, cb) {
        var cal = night ? root.calById(night.calendarId) : null
        root.coreAsync("createCalendar", [((cal && cal.name) || "Our events") + " (public)", (cal && cal.color) || "#6ef600", ""], function (r) {
            var id = root.unq(r) || String(root.j(r, "") || "")
            if (!id) { root.notify(Fq.t("Couldn't create the calendar."), true); cb(""); return }
            root.coreAsync("updateCalendarMeta", [id, JSON.stringify({ open: false, description: "What's on. Published from Freequencies." })], function () { cb(id) })
        })
    }
    // ── duplicate a night (#22): next week, as a Hold; opens the copy ─────────
    property bool dupBusy: false
    function duplicateNight(night) {
        if (!night || root.dupBusy) return
        var c = Dup.copyOf(night)
        root.dupBusy = true
        root.coreAsync("createEvent", [night.calendarId, JSON.stringify(c.event)], function (r) {
            var id = root.unq(r) || String(root.j(r, "") || "")
            if (!id) { root.dupBusy = false; root.notify(Fq.t("Couldn't duplicate the event."), true); return }
            var left = c.items.length
            function done() {
                root.dupBusy = false
                root.notify(Fq.t("Duplicated to ") + Fq.fmtDate(new Date(c.event.startTime), "ddd d MMM") + Fq.t(" as a Hold"))
                root.refresh()
                var d = new Date(c.event.startTime); root.selectedDay = d; root.viewMonth = d
                root.selectedNight = { id: id, seriesId: id, occ: c.event.startTime, calendarId: night.calendarId, startTime: c.event.startTime, endTime: c.event.endTime }
            }
            if (!left) { done(); return }
            for (var i = 0; i < c.items.length; i++) {
                var it = Ext.item(c.items[i].kind, id, c.items[i].data, c.items[i].kind === "tags" ? Ext.freshId("tags", id) : "")
                root.coreAsync("postExt", [night.calendarId, JSON.stringify(it)], function () { if (--left === 0) done() })
            }
        })
    }
    function copyInvite(calId, role) {
        root.coreAsync("createInvite", [calId, role], function (r) {
            var res = root.j(r, {})
            if (res && res.ok && res.link) root.copyText(String(res.link)); else root.notify(Fq.t("Couldn't make a link") + (res && res.error ? ": " + res.error : "."), true)
        })
    }
    // ── joining by invite only (ADR 0017, fq/lib/invites.js, fq/popups/PeoplePopup.qml) ──
    // One invite = a one-time Scala ticket in each collective calendar I manage, packed into one code;
    // its record (who it's for, by whom, expiry) sits on the members anchor so every organiser sees it.
    readonly property var membersAnchor: Invites.anchorOf(root.memberEvents, root.freqCals.map(function (c) { return c.id }))
    readonly property var homeCal: Invites.homeCal(root.freqCals, root.membersAnchor, root.addrFor)
    readonly property var collectiveCals: root.freqCals.concat(root.fundingCals)
    readonly property var calsById: { var m = {}; root.collectiveCals.forEach(function (c) { m[c.id] = c }); return m }
    readonly property bool canInvite: !!root.homeCal && Invites.canManage(root.homeCal, root.addrFor(root.homeCal))
    readonly property string collectiveName: root.homeCal ? (root.homeCal.name || "") : ""
    readonly property var people: Invites.peopleOf(root.homeCal, root.membersAnchor)
    readonly property var inviteList: Invites.invitesOf(root.membersAnchor, root.calsById, root.nowTick)
    readonly property var strangers: root.canInvite ? Invites.strangersOf(root.freqCals, root.scalaEvents, root.membersAnchor) : []
    readonly property var openCollectiveCals: Invites.openCals(root.freqCals).filter(function (c) { return Invites.canManage(c, root.addrFor(c)) })
    // ── you (ADR 0019): your name for the collective, your role, what you added ──
    function setMyName(name) {
        var nm = Invites.str(name, 60).trim()
        if (!nm) { root.notify(Fq.t("Write a name."), true); return }
        availStore.name = nm
        var a = root.membersAnchor
        if (!a) { root.notify(Fq.t("Saved on this computer.")); return }
        var mine = Invites.arrivalsOf(a).byAuthor[root.addrFor(root.calById(a.calendarId))]
        root.putLatest(a, "joined", Invites.joinedData(nm, mine ? mine.invite : ""), Fq.t("Name saved. The collective sees it after the next sync."))
    }
    function myEventsCount() { return root.freqNights.filter(function (e) { return root.isMineOn(e, e.creatorId) }).length }
    function myNetCount() {
        var a = root.networkAnchor; if (!a) return 0
        var n = 0
        ;["venue", "gear", "crew", "media", "post", "pool", "answer"].forEach(function (k) { n += Ext.extOf(a, k).filter(function (x) { return root.isMineOn(a, Ext.str(x.author)) }).length })
        return n
    }
    function openWhoYouAre() { root.refreshIdentities(); identitiesPopup.open() }
    function showOnlyMine() { identitiesPopup.close(); root.section = "network"; networkView.onlyMine = true }
    function myName() { var a = Invites.arrivalsOf(root.membersAnchor).byAuthor[root.addrFor(root.homeCal)]; return (a && a.name) || availStore.name || "" }
    property bool collInviteBusy: false
    // form = { forName, role: member|organiser, days, cals: [calId] }; cb(code, message) on success.
    function createCollectiveInvite(form, cb) {
        if (root.collInviteBusy) return
        var forName = Invites.str(form.forName)
        if (!forName) { root.notify(Fq.t("Say who the invite is for."), true); return }
        var role = Invites.roleOf(form.role), cals = (form.cals || []).map(function (id) { return root.calsById[id] })
            .filter(function (c) { return !!c && Invites.canManage(c, root.addrFor(c)) })
        if (!root.homeCal || !cals.some(function (c) { return c.id === root.homeCal.id })) { root.notify(Fq.t("Only organisers can invite."), true); return }
        root.collInviteBusy = true
        var inv = { collective: root.collectiveName, forName: forName, by: root.myName(), role: role.k,
                    exp: Invites.expiryOf(form.days, Date.now()), record: "invite:" + Ext.rnd() + Ext.rnd(), links: [] }
        var tickets = [], left = cals.length, failed = []
        function fail(msg) { root.collInviteBusy = false; root.notify(msg, true) }
        function withAnchor(next) {
            if (root.membersAnchor) { next(root.membersAnchor); return }
            root.coreAsync("createEvent", [root.homeCal.id, JSON.stringify(Invites.anchorEvent(root.collectiveName))], function (r) {
                var id = root.unq(r) || String(root.j(r, "") || "")
                if (!id) { fail(Fq.t("Couldn't set up the members list in this calendar.")); return }
                next({ id: id, calendarId: root.homeCal.id })
            })
        }
        function done() {
            if (!tickets.length) { fail(Fq.t("Couldn't create the invite: ") + failed.join(", ")); return }
            withAnchor(function (anchor) {
                var it = Ext.item("invite", anchor.id, Invites.recordData(inv, tickets), inv.record)
                root.coreAsync("postExt", [anchor.calendarId, JSON.stringify(it)], function () {
                    root.collInviteBusy = false
                    inv.code = Invites.encode(inv)
                    root.refresh()
                    if (failed.length) root.notify(Fq.t("Invite made, without: ") + failed.join(", "), true)
                    if (cb) cb(inv.code, Invites.message(inv, Fq.fmtDate(new Date(inv.exp), "d MMMM"), Fq.t))
                })
            })
        }
        cals.forEach(function (c) {
            root.coreAsync("createInvite", [c.id, role.scala], function (r) {
                var res = root.j(r, null)
                if (res && res.ok && res.link && res.ticket) { tickets.push({ cal: c.id, ticket: String(res.ticket) }); inv.links.push({ cal: c.id, name: c.name || "", link: String(res.link) }) }
                else failed.push(c.name || c.id)
                if (--left === 0) done()
            })
        })
    }
    // The code again, for an invite this device made (Scala keeps the ticket keys it created).
    function inviteCodeAgain(rec) {
        var d = rec.d, links = []
        ;(d.tickets || []).forEach(function (t) { var c = root.calsById[t.cal], l = c && c.inviteLinks ? c.inviteLinks[t.ticket] : ""; if (l) links.push({ cal: t.cal, name: c.name || "", link: l }) })
        if (!links.length) return ""
        var inv = { collective: root.collectiveName, forName: d.for, by: d.by, role: d.role, exp: d.exp, record: rec.id, links: links }
        inv.code = Invites.encode(inv)
        return Invites.message(inv, Fq.fmtDate(new Date(d.exp), "d MMMM"), Fq.t)
    }
    // Withdraw: every still-pending ticket, then the record (an organiser may delete anyone's item).
    function withdrawInvite(rec) {
        var ts = (rec.d.tickets || []).filter(function (t) { var c = root.calsById[t.cal]; return c && c.invites && c.invites[t.ticket] && Invites.canManage(c, root.addrFor(c)) })
        var left = ts.length + 1
        function step() { if (--left === 0) { root.refresh(); root.notify(Fq.t("Invite withdrawn.")) } }
        ts.forEach(function (t) { root.coreAsync("revokeInvite", [t.cal, t.ticket], step) })
        if (root.membersAnchor) root.coreAsync("deleteExt", [root.membersAnchor.calendarId, rec.id], step); else step()
    }
    // After each refresh: withdraw pending tickets of expired invites (any organiser's app does it).
    property var withdrawn: ({})
    function autoWithdraw() {
        if (!root.membersAnchor) return
        var todo = Invites.toWithdraw(root.membersAnchor, root.calsById, Date.now(), function (calId) { var c = root.calsById[calId]; return Invites.canManage(c, root.addrFor(c)) })
        todo.forEach(function (t) {
            var k = t.cal + "/" + t.ticket; if (root.withdrawn[k]) return
            var w = {}; for (var x in root.withdrawn) w[x] = root.withdrawn[x]; w[k] = true; root.withdrawn = w
            root.coreAsync("revokeInvite", [t.cal, t.ticket], function () {})
        })
    }
    onMembersAnchorChanged: { Qt.callLater(root.autoWithdraw); Qt.callLater(root.sayHello) }
    Timer { interval: 600000; repeat: true; running: root.ready; onTriggered: root.autoWithdraw() }
    // Joining: one handleShareLink per calendar in the code; then, once the members anchor has
    // synced, post my name so the collective sees who arrived.
    Settings { id: helloStore; category: "freequencies-invites"; property string pending: "" }
    function joinWithInvite(inv, name, appear, identity, cb) {
        if (Invites.expired(inv, Date.now())) { root.notify(Fq.t("This invite has expired. Ask for a new one."), true); return }
        if (root.joinBusy) return
        root.joinBusy = true
        var left = inv.links.length, ok = 0
        var calIds = inv.links.map(function (l) { return l.cal })
        if (name) availStore.name = name
        helloStore.pending = JSON.stringify({ name: Invites.str(name, 60), invite: inv.record, cals: calIds })
        inv.links.forEach(function (l) {
            root.coreAsync("handleShareLink", [l.link, root.appearArg(appear, identity || root.defaultIdentityId)], function (r) {
                if (root.j(r, false) === true) ok++
                if (--left === 0) {
                    root.joinBusy = false
                    root.refresh()
                    root.notify(ok ? Fq.t("Welcome to %1! Your role arrives once the invite has synced.", [inv.collective || Fq.t("the collective")])
                                   : Fq.t("Couldn't join — the code may be damaged."), !ok)
                    if (cb) cb(ok > 0)
                }
            })
        })
    }
    function sayHello() {
        var p = null; try { p = JSON.parse(helloStore.pending || "null") } catch (e) { p = null }
        var a = root.membersAnchor
        if (!p || !a || (p.cals || []).indexOf(a.calendarId) < 0) return
        var cal = root.calById(a.calendarId), me = root.addrFor(cal)
        helloStore.pending = ""
        if (!me || Invites.saidHello(a, me)) return
        root.coreAsync("postExt", [a.calendarId, JSON.stringify(Ext.item("joined", a.id, Invites.joinedData(p.name, p.invite), "joined:" + Ext.rnd()))], function () { root.refresh() })
    }
    // Let in someone who came with an old plain link (member), or remove someone (every collective calendar).
    function letIn(addr, role) {
        var c = root.homeCal; if (!c) return
        root.coreAsync("addMemberByIdentity", [c.id, addr, Invites.roleOf(role).scala], function (r) {
            var res = root.j(r, null)
            root.refresh(); root.notify(res && res.ok ? Fq.t("Let in.") : Fq.t("Couldn't add: ") + ((res && res.error) || ""), !(res && res.ok))
        })
    }
    function setPersonRole(addr, role) { root.letIn(addr, role) }
    function removePerson(addr) {
        var cs = root.collectiveCals.filter(function (c) { return (c.roles || {})[addr] && Invites.canManage(c, root.addrFor(c)) })
        var left = cs.length; if (!left) return
        cs.forEach(function (c) { root.coreAsync("removeMember", [c.id, addr], function () { if (--left === 0) { root.refresh(); root.notify(Fq.t("Removed from the collective.")) } }) })
    }
    // Invite-only needs Closed calendars: on Open ones anyone holding an old link can add nights.
    function closeCalendar(c) {
        root.coreAsync("updateCalendarMeta", [c.id, JSON.stringify({ open: false, collab: false })], function () { root.refresh(); root.notify(Fq.t("Now only members with a role can add nights.")) })
    }
    // ── quick new night: name, date, venue, times, line-up (+ optional details) ──
    // The form lives in fq/popups/NewNightPopup.qml; the full Scala editor stays one click away.
    function openQuickNight() {
        var w = root.freqCals.filter(function (c) { return root.canAddTo(c) })
        if (w.length === 0) { root.openNewEvent(); return }   // no Freequencies calendar yet: Scala's editor
        quickNight.openFor(w, root.selectedDay)
    }
    property bool quickBusy: false
    function createQuickNight(calId, form, cb) {
        var r = Details.quickNight(form)
        if (r.error) { root.notify(r.error, true); return }
        if (root.quickBusy) return
        root.quickBusy = true
        root.coreAsync("createEvent", [calId, JSON.stringify(r.event)], function (res) {
            var id = root.unq(res) || String(root.j(res, "") || "")
            if (!id) { root.quickBusy = false; root.notify(Fq.t("Couldn't add the event. You may not be able to add to this calendar."), true); return }
            root.lastCalId = calId
            var left = r.items.length
            function done() {
                root.quickBusy = false
                root.notify(Fq.t("Added “") + r.event.title + Fq.t("” on ") + Fq.fmtDate(new Date(r.event.startTime), "ddd d MMM"))
                root.refresh()
                var d = new Date(r.event.startTime); root.selectedDay = d; root.viewMonth = d
                root.selectedNight = { id: id, seriesId: id, occ: r.event.startTime, calendarId: calId, startTime: r.event.startTime, endTime: r.event.endTime }
                if (root.section !== "production") root.section = "calendar"
                if (cb) cb(true)
            }
            if (!left) { done(); return }
            for (var i = 0; i < r.items.length; i++) {
                var k = r.items[i].kind
                var it = Ext.item(k, id, r.items[i].data, k === "details" ? Ext.freshId("details", id) : k + ":" + Ext.rnd())
                root.coreAsync("postExt", [calId, JSON.stringify(it)], function () { if (--left === 0) done() })
            }
        })
    }
    // A night's optional details (one "details" item, newest wins): fq/sections/DetailsSection.qml.
    function saveDetails(night, form, cb) {
        var r = Details.detailsData(form)
        if (r.error) { root.notify(r.error, true); return }
        root.putLatest(night, "details", r.data, "Saved")
        if (cb) cb(true)
    }

    // ── funding library (fq/lib/funding.js, fq/views/FundingView.qml) ──
    readonly property var fundingCal: root.fundingCals.length ? root.fundingCals[0] : null
    readonly property var fundingAnchor: root.fundingCal ? Funding.anchorOf(root.fundingEvents, root.fundingCal.id) : null
    property bool fundingBusy: false
    // Make the shared Funding calendar (collaborative, so every member can add documents) and its anchor.
    function setupFunding() {
        if (root.fundingBusy) return
        root.fundingBusy = true
        function anchor(calId) {
            root.coreAsync("createEvent", [calId, JSON.stringify(Funding.anchorEvent())], function () {
                root.fundingBusy = false; root.notify(Fq.t("Funding library ready. Share it with your collective from the Funding tab.")); root.refresh()
            })
        }
        if (root.fundingCal) { anchor(root.fundingCal.id); return }   // calendar there, anchor missing
        root.coreAsync("createCalendar", ["Funding library", "#c6ff00", root.appearArg(root.newCalAppear, root.createDefaultOwner)], function (r) {
            var id = root.unq(r) || String(root.j(r, "") || "")
            if (!id) { root.fundingBusy = false; root.notify(Fq.t("Couldn't create the funding library."), true); return }
            var meta = { schema: Funding.fundingSchema([]), open: true, collab: true, description: "Freequencies funding library: winning applications and links to funding." }
            root.coreAsync("updateCalendarMeta", [id, JSON.stringify(meta)], function () { anchor(id) })
        })
    }
    function postFunding(item, okMsg, cb) {
        var a = root.fundingAnchor
        if (!a) { root.notify(Fq.t("Set up the funding library first."), true); return }
        item.target = a.id
        root.postItem(a, item, okMsg, cb)
    }
    function deleteFunding(id, okMsg, cb) { if (root.fundingAnchor) root.deleteItem(root.fundingAnchor, id, okMsg, cb) }
    // Upload a document onto the anchor (Logos Storage, sealed with the library's key). When it lands,
    // it's added to the anchor's attachments and handed to the open application form.
    property var fundUploaded: []          // [{cid, name}] since the form opened
    function uploadToFunding(fileUrl) {
        var a = root.fundingAnchor
        if (!a || root.attachBusy) return
        var path = decodeURIComponent(("" + fileUrl).replace(/^file:\/\//, "")), name = path.split("/").pop()
        root.attachNightId = a.id
        root.attachBusy = true; root.attachDiag = ""; root.attachMsg = "Sealing + uploading " + name + "…"
        root.coreAsync("uploadAttachment", [a.calendarId, path, name, ""], function (r) {
            var ref = root.unq(r)
            if (!ref) { root.attachBusy = false; root.attachMsg = "Upload failed to start"; return }
            root.attachPollRef = ref; root.attachPollMode = "upload-fund"; attachPoll.restart()
        })
    }

    function kithName(b) {
        if (b.contact) for (var i = 0; i < root.kithArtists.length; i++) if (root.kithArtists[i].id === b.contact) return root.kithArtists[i].name
        return b.name
    }
    readonly property var dragProxyItem: dragProxy        // night cards drag with Scala's proxy (#7)
    // ── the board (#9) ──
    property string laneBy: "venue"                       // "venue" | "status" | "calendar"
    function boardLabel(d) {
        var a = new Date(d.getFullYear(), d.getMonth(), d.getDate() - ((d.getDay() + 6) % 7)), b = new Date(a.getFullYear(), a.getMonth(), a.getDate() + 13)
        return Fq.fmtDate(a, "d MMM") + " – " + Fq.fmtDate(b, "d MMM yyyy")
    }
    // Dropped on the board: move to that day (time of day kept) and, for venue / status lanes, set it.
    function moveNightTo(occ, day, by, laneId) {
        var night = root.eventById(occ.seriesId || occ.id)
        if (!night) return
        if (!root.canEditNight(night)) { root.notify(Fq.t("You can't move events on this calendar."), true); return }
        var setField = (by === "venue" || by === "status") && laneId !== "—" && laneId !== Nights.fieldOf(night, by)
        if (by === "calendar" && laneId !== night.calendarId) root.notify(Fq.t("Events can't move between calendars: duplicate it there instead."), true)
        if (!setField) { root.moveEventToDay(occ, day); return }
        var s = new Date(occ.startTime), ns = new Date(day.getFullYear(), day.getMonth(), day.getDate(), s.getHours(), s.getMinutes(), 0, 0)
        var shift = ns.getTime() - occ.startTime
        root.editNight(night, function (up) { up.startTime += shift; up.endTime = (up.endTime || up.startTime) + shift; up.fields[by] = laneId },
                       "Moved to " + Fq.fmtDate(ns, "ddd d MMM") + " · " + laneId)
    }
    // Occurrences on a day, from the cached month expansion (month cells).
    function nightsOnDay(d) {
        var out = [], occ = root.monthOccurrences
        for (var i = 0; i < occ.length; i++) if (root.sameDay(new Date(occ[i].startTime), d)) out.push(occ[i])
        return out
    }
    // Day timeline (calMode "day"): all-day band + hour-bucketed schedule for a day.
    function dayAllDay(d) { var a = root.eventsOnDay(d); var out = []; for (var i = 0; i < a.length; i++) if (a[i].allDay) out.push(a[i]); return out }
    function dayTimeline(d) {
        var a = root.eventsOnDay(d); var timed = []
        for (var i = 0; i < a.length; i++) if (!a[i].allDay) timed.push(a[i])
        timed.sort(function (x, y) { return x.startTime - y.startTime })
        var lo = 8, hi = 20
        for (var j = 0; j < timed.length; j++) {
            var s = new Date(timed[j].startTime).getHours()
            var e = new Date(timed[j].endTime); var eh = e.getHours() + (e.getMinutes() > 0 ? 1 : 0)
            lo = Math.min(lo, s); hi = Math.max(hi, Math.min(23, eh))
        }
        var rows = []
        for (var h = lo; h <= hi; h++) {
            var items = []
            for (var k = 0; k < timed.length; k++) if (new Date(timed[k].startTime).getHours() === h) items.push(timed[k])
            rows.push({ hour: h, items: items })
        }
        return rows
    }
    function hh(h) { return (h < 10 ? "0" + h : "" + h) + ":00" }
    function writableCalendars() {
        var out = []
        for (var i = 0; i < calendars.length; i++) if (calendars[i].encryptionKey || calendars[i].creatorId !== undefined) out.push(calendars[i])
        return out.length ? out : calendars
    }
    function calById(id) {
        for (var i = 0; i < calendars.length; i++) if (calendars[i].id === id) return calendars[i]
        return null
    }
    // ── Freequencies calendars (#5, fq/lib/nights.js) ─────────────────────────
    readonly property var statuses: Nights.statuses
    readonly property var types: Nights.types
    function fieldOf(ev, k) { return Nights.fieldOf(ev, k) }
    readonly property var freqCals: root.calendars.filter(function (c) { return Nights.isFreqCal(c) })
    readonly property var otherCals: root.calendars.filter(function (c) { return !Nights.isFreqCal(c) })
    function isFreqCal(c) { return Nights.isFreqCal(c) }
    function isEditorOf(c) { return Nights.isEditorOf(c) }
    function canEditNight(ev) { return Nights.canEdit(ev, ev ? root.calById(ev.calendarId) : null) }
    // Why a calendar can't be adopted: Nights' rules, plus: it holds public copies (#21).
    function adoptReason(c) {
        var why = Nights.adoptBlocker(c)
        if (why) return why
        for (var i = 0; i < root.events.length; i++) if (root.events[i].calendarId === c.id && String(root.events[i].id).indexOf("pub-") === 0)
            return "Holds public copies of events, so it stays a public calendar"
        return ""
    }
    function adoptCalendar(c) {
        var why = root.adoptReason(c)
        if (why) { root.notify(why + ".", true); return }
        root.coreAsync("updateCalendarMeta", [c.id, JSON.stringify({ schema: Nights.adoptedSchema(c.schema) })], function (r) {
            if (root.j(r, false) === true || String(r) === "true") {
                var o = {}; for (var k in root.shownOthers) o[k] = root.shownOthers[k]; delete o[c.id]; root.shownOthers = o
                root.notify("“" + (c.name || Fq.t("Calendar")) + Fq.t("” now uses Freequencies fields")); root.refresh()
            } else root.notify(Fq.t("Couldn't update “") + (c.name || Fq.t("the calendar")) + Fq.t("”. Only its owner or editors can change its fields."), true)
        })
    }

    // Schema for a calendar, always an array (missing/empty → []).
    function schemaFor(calId) {
        var c = calById(calId)
        return (c && c.schema && c.schema.length) ? c.schema : []
    }
    // Short, human-friendly form of an identity string for history/roles lines.
    function shortAuthor(a) {
        if (!a) return "?"
        var s = String(a)
        if (s.indexOf("scala-") === 0) s = s.substring(6)
        return s.substring(0, 6)
    }
    function sameDay(a, b) {
        return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate()
    }
    // Events filtered by the active calendar filter (null-safe on old events).
    function eventsFiltered() {
        var out = []
        for (var i = 0; i < events.length; i++) {
            var e = events[i]
            if (filterCalId !== "" && e.calendarId !== filterCalId) continue  // single-focus filter
            if (root.effHidden[e.calendarId]) continue                         // hidden calendars
            if (!root.matchesFieldFilter(e, root.activeFilter)) continue      // field filter
            if (!Filters.matches(e, root.nightFilter)) continue               // Freequencies filters (#24)
            out.push(e)
        }
        return out
    }
    // Look up a master event by id (recurrence edits operate on the master).
    function eventById(id) {
        for (var i = 0; i < events.length; i++) if (events[i].id === id) return events[i]
        return null
    }

    // ── recurrence expansion (identical algorithm to the mobile app) ───────────
    function expandEvent(ev, winStart, winEnd) {
        var dur = Math.max(0, (ev.endTime || ev.startTime) - ev.startTime);
        var r = ev.recur;
        function mk(s){ var o={}; for (var k in ev) o[k]=ev[k]; o.startTime=s; o.endTime=s+dur; o.seriesId=ev.id; o.occ=s; return o; }
        if (!r || !r.freq) return (ev.startTime+dur>=winStart && ev.startTime<=winEnd) ? [mk(ev.startTime)] : [];
        var interval = Math.max(1, Math.floor(r.interval||1));
        var hardUntil = (typeof r.until === "number") ? r.until : Infinity;
        var out=[]; var cur=new Date(ev.startTime);
        for (var i=0;i<500;i++){
            var s=cur.getTime();
            if (s>hardUntil || s>winEnd) break;
            if (s+dur>=winStart) out.push(mk(s));
            if (r.freq==="daily") cur.setDate(cur.getDate()+interval);
            else if (r.freq==="weekly") cur.setDate(cur.getDate()+7*interval);
            else if (r.freq==="monthly") cur.setMonth(cur.getMonth()+interval);
            else if (r.freq==="yearly") cur.setFullYear(cur.getFullYear()+interval);
            else break;
        }
        return out;
    }
    function expandEvents(events, winStart, winEnd) {
        var out=[]; for (var i=0;i<events.length;i++){ var xs=expandEvent(events[i], winStart, winEnd); for (var k=0;k<xs.length;k++) out.push(xs[k]); }
        out.sort(function(a,b){return a.startTime-b.startTime;}); return out;
    }
    function recurLabel(r){ if(!r||!r.freq) return "Does not repeat"; var n=Math.max(1,Math.floor(r.interval||1)); var u={daily:"day",weekly:"week",monthly:"month",yearly:"year"}[r.freq]; var b=(n===1?("Every "+u):("Every "+n+" "+u+"s")); return r.until?(b+", until "+new Date(r.until).toLocaleDateString()):b; }

    // Cached expansion covering the whole visible 6×7 grid; re-evaluates when the
    // month, event set, or calendar filter changes.
    property var monthOccurrences: root.computeMonthOccurrences(root.viewMonth, root.events, root.filterCalId, root.effHidden, root.activeFilter, root.nightFilter)
    function computeMonthOccurrences(vm, evs, fcal, hidden, ff, nf) {
        var first = new Date(vm.getFullYear(), vm.getMonth(), 1)
        var offset = (first.getDay() + 6) % 7
        var firstCell = new Date(first.getFullYear(), first.getMonth(), 1 - offset)
        var ws = new Date(firstCell.getFullYear(), firstCell.getMonth(), firstCell.getDate(), 0, 0, 0, 0).getTime()
        var we = ws + 42 * 24 * 3600 * 1000 - 1
        var src = []
        for (var i = 0; i < evs.length; i++) {
            if (fcal !== "" && evs[i].calendarId !== fcal) continue
            if (hidden[evs[i].calendarId]) continue
            if (ff && !root.matchesFieldFilter(evs[i], ff)) continue
            if (nf && !Filters.matches(evs[i], nf)) continue                    // Freequencies filters (#24)
            src.push(evs[i])
        }
        return root.expandEvents(src, ws, we)
    }

    // ── clash warnings (same algorithm as mobile src/lib/clashes.ts) ──────────
    // Timed occurrences in the same calendar whose times overlap. A hint only: nothing is
    // stored. All-day and zero-length occurrences never clash. Covers the visible month grid.
    function occKey(o) { return o.seriesId + "@" + o.occ }
    function findClashes(occs) {
        var groups = {}, out = {}
        for (var i = 0; i < occs.length; i++) {
            var o = occs[i]
            if (o.allDay || !(o.endTime > o.startTime) || !o.calendarId) continue
            if (o.calendarId === Listings.LISTINGS_CAL) continue   // public listings overlap by nature
            (groups[o.calendarId] = groups[o.calendarId] || []).push(o)
        }
        function add(a, b) { var k = root.occKey(a); (out[k] = out[k] || []).push(b) }
        for (var g in groups) {
            var list = groups[g]
            list.sort(function (a, b) { return (a.startTime - b.startTime) || (root.occKey(a) < root.occKey(b) ? -1 : (root.occKey(a) > root.occKey(b) ? 1 : 0)) })
            for (var x = 0; x < list.length; x++)
                for (var y = x + 1; y < list.length && list[y].startTime < list[x].endTime; y++) {
                    if (root.occKey(list[x]) === root.occKey(list[y])) continue
                    add(list[x], list[y]); add(list[y], list[x])
                }
        }
        for (var k in out) out[k].sort(function (a, b) { return a.startTime - b.startTime })
        return out
    }
    // A filter hides events, not clashes: compare against the unfiltered month.
    property var clashMap: root.findClashes(root.computeMonthOccurrences(root.viewMonth, root.events, root.filterCalId, root.effHidden, null))
    function clashesOf(ev) { return (ev && ev.seriesId !== undefined && root.clashMap[root.occKey(ev)]) || [] }
    function clashMark(ev) { var n = root.clashesOf(ev).length + root.nightClashesOf(ev).length; return n ? "⚠ " : "" }
    // Freequencies (#25): venue double-booked, artist or crew in two places, across all Freequencies
    // calendars, over the month grid and the board's two weeks (unfiltered, like Scala's).
    readonly property var nightClashMap: {
        var first = new Date(root.viewMonth.getFullYear(), root.viewMonth.getMonth(), 1)
        var a = new Date(first.getFullYear(), first.getMonth(), 1 - ((first.getDay() + 6) % 7) - 14).getTime(), b = a + 84 * 864e5
        var sd = new Date(root.selectedDay); sd.setHours(0, 0, 0, 0)
        a = Math.min(a, sd.getTime() - 14 * 864e5); b = Math.max(b, sd.getTime() + 21 * 864e5)
        return Clashes.clashes(root.expandEvents(root.freqNights, a, b))
    }
    function nightClashesOf(ev) { return (ev && ev.seriesId !== undefined && root.nightClashMap[Clashes.occKey(ev)]) || [] }
    // Softer notes (same week, 3+ nights a month): over the same span, not counted in the ⚠ marks.
    readonly property var nightBusyMap: {
        var first = new Date(root.viewMonth.getFullYear(), root.viewMonth.getMonth(), 1)
        var a = new Date(first.getFullYear(), first.getMonth() - 1, 1).getTime(), b = new Date(first.getFullYear(), first.getMonth() + 2, 1).getTime()
        var sd = new Date(root.selectedDay); sd.setHours(0, 0, 0, 0)
        a = Math.min(a, new Date(sd.getFullYear(), sd.getMonth(), 1).getTime()); b = Math.max(b, new Date(sd.getFullYear(), sd.getMonth() + 1, 1).getTime())
        return Clashes.busy(root.expandEvents(root.freqNights, a, b))
    }
    function nightBusyOf(ev) { return (ev && ev.seriesId !== undefined && root.nightBusyMap[Clashes.occKey(ev)]) || [] }

    function eventsOnDay(d) {
        var ds = new Date(d.getFullYear(), d.getMonth(), d.getDate(), 0, 0, 0, 0).getTime()
        var de = ds + 24 * 3600 * 1000 - 1
        var occ = expandEvents(eventsFiltered(), ds, de)
        var out = []
        for (var i = 0; i < occ.length; i++) if (sameDay(new Date(occ[i].startTime), d)) out.push(occ[i])
        return out
    }
    function dotsOnDay(d) {
        var cols = []
        var occ = root.monthOccurrences
        for (var i = 0; i < occ.length && cols.length < 4; i++)
            if (sameDay(new Date(occ[i].startTime), d)) cols.push(evColor(occ[i]))
        return cols
    }
    function fmtTime(ms) { return Fq.fmtTime(new Date(ms), "hh:mm") }
    // Custom-field values as badges (status/type/tags) — skip empty + long, cap at 4.
    function fieldValues(ev) {
        var out = []
        if (ev && ev.fields) for (var k in ev.fields) { var v = String(ev.fields[k]); if (v.length > 0 && v.length <= 24) out.push(v) }
        return out.slice(0, 4)
    }
    // ── view filters (same logic as mobile src/lib/filters.ts) ──────────────────
    // One custom-field value at a time (enum options and yes/no fields of the shown calendars),
    // applied to every view; plus date-range presets for search results. View-only.
    property var fieldFilter: null        // { key, value } or null
    property string rangeId: "next90"
    property bool rangePicked: false      // until picked, a search covers ±1 year
    readonly property var ranges: [
        { id: "next7", label: Fq.t("Next 7 days") }, { id: "next30", label: Fq.t("Next 30 days") }, { id: "next90", label: Fq.t("Next 90 days") },
        { id: "past30", label: Fq.t("Past 30 days") }, { id: "year", label: Fq.t("This year") }, { id: "all", label: Fq.t("±1 year") }]
    function filterChoices(cals, hidden) {
        var out = [], seen = {}
        function push(key, value, label) { var id = key + "\u0000" + value; if (seen[id]) return; seen[id] = true; out.push({ key: key, value: value, label: label }) }
        for (var i = 0; i < cals.length; i++) {
            if (hidden[cals[i].id]) continue
            var sc = cals[i].schema || []
            for (var j = 0; j < sc.length; j++) {
                var f = sc[j]; if (!f || !f.key) continue
                var name = f.label || f.key
                if (f.type === "enum") { var o = f.options || []; for (var k = 0; k < o.length; k++) if (o[k]) push(f.key, o[k], name + ": " + o[k]) }
                else if (f.type === "bool") push(f.key, "true", name)
            }
        }
        return out
    }
    // Freequencies (#24): status and type have their own filter bar above the grid; the sidebar keeps
    // the calendars' other fields.
    readonly property var fieldChoices: root.filterChoices(root.calendars, root.effHidden).filter(function (c) { return c.key !== "status" && c.key !== "type" })
    property var nightFilter: Filters.empty()
    // A filter whose field/value no longer exists in a shown calendar's schema is ignored.
    readonly property var activeFilter: {
        var f = root.fieldFilter; if (!f) return null
        for (var i = 0; i < root.fieldChoices.length; i++) if (root.fieldChoices[i].key === f.key && root.fieldChoices[i].value === f.value) return f
        return null
    }
    function matchesFieldFilter(ev, f) {
        if (!f) return true
        var v = ev && ev.fields ? ev.fields[f.key] : undefined
        if (f.value === "true") return v === true || v === "true"
        return v !== undefined && v !== null && String(v) === f.value
    }
    function rangeWindow(id, now) {
        var d = new Date(now); d.setHours(0, 0, 0, 0); var today = d.getTime()
        function day(n) { var x = new Date(today); x.setDate(x.getDate() + n); return x.getTime() }
        if (id === "next7") return [today, day(7) - 1]
        if (id === "next30") return [today, day(30) - 1]
        if (id === "past30") return [day(-30), day(1) - 1]
        if (id === "year") { var y = new Date(today).getFullYear(); return [new Date(y, 0, 1).getTime(), new Date(y + 1, 0, 1).getTime() - 1] }
        if (id === "all") return [day(-365), day(366) - 1]
        return [today, day(90) - 1]
    }
    readonly property string effectiveRange: (root.searching && !root.rangePicked) ? "all" : root.rangeId

    // ── search (#) — match events across ALL dates by title/location/notes/calendar/fields ──
    property string searchQuery: ""
    // Occurrences within the chosen date range (search defaults to ±1 year) that match `q`.
    function eventsMatching(q, rangeId) {
        q = (q || "").trim().toLowerCase()
        if (q === "") return []
        var w = root.rangeWindow(rangeId || "all", Date.now())
        var src = root.expandEvents(eventsFiltered(), w[0], w[1]); var out = []
        for (var i = 0; i < src.length; i++) {
            var ev = src[i]
            var hay = ((ev.title || "") + " " + (ev.location || "") + " " + (ev.description || "") + " " + calName(ev.calendarId) + Filters.extraHay(ev)).toLowerCase()
            if (ev.fields) for (var k in ev.fields) hay += " " + String(ev.fields[k]).toLowerCase()
            if (hay.indexOf(q) >= 0) out.push(ev)
        }
        out.sort(function (a, b) { return a.startTime - b.startTime })
        return out
    }
    readonly property bool searching: root.searchQuery.trim() !== ""
    readonly property var searchResults: root.searching ? root.eventsMatching(root.searchQuery, root.effectiveRange) : []
    // ── month / week view ────────────────────────────────────────────────────
    property string calMode: "month"   // "month" | "week"
    function weekDaysOf(d) {
        var mon = new Date(d.getFullYear(), d.getMonth(), d.getDate() - ((d.getDay() + 6) % 7))
        var out = []
        for (var i = 0; i < 7; i++) out.push(new Date(mon.getFullYear(), mon.getMonth(), mon.getDate() + i))
        return out
    }
    function weekLabel(d) {
        var w = weekDaysOf(d); var a = w[0]; var b = w[6]
        var mo = ["Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"]
        if (a.getMonth() === b.getMonth()) return a.getDate() + " – " + b.getDate() + " " + mo[a.getMonth()] + " " + a.getFullYear()
        return a.getDate() + " " + mo[a.getMonth()] + " – " + b.getDate() + " " + mo[b.getMonth()] + " " + b.getFullYear()
    }
    function goPrev() {
        if (calMode === "week" || calMode === "board") { var d = new Date(selectedDay.getFullYear(), selectedDay.getMonth(), selectedDay.getDate() - 7); selectedDay = d; viewMonth = d }
        else if (calMode === "day") { var dd = new Date(selectedDay.getFullYear(), selectedDay.getMonth(), selectedDay.getDate() - 1); selectedDay = dd; viewMonth = dd }
        else viewMonth = new Date(viewMonth.getFullYear(), viewMonth.getMonth() - 1, 1)
    }
    function goNext() {
        if (calMode === "week" || calMode === "board") { var d = new Date(selectedDay.getFullYear(), selectedDay.getMonth(), selectedDay.getDate() + 7); selectedDay = d; viewMonth = d }
        else if (calMode === "day") { var dd = new Date(selectedDay.getFullYear(), selectedDay.getMonth(), selectedDay.getDate() + 1); selectedDay = dd; viewMonth = dd }
        else viewMonth = new Date(viewMonth.getFullYear(), viewMonth.getMonth() + 1, 1)
    }
    function pad(n) { return (n < 10 ? "0" : "") + n }
    function fmtDateInput(d) { return d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate()) }
    function fmtTimeInput(d) { return pad(d.getHours()) + ":" + pad(d.getMinutes()) }
    function parseDateTime(dateStr, timeStr) {
        var dp = dateStr.split("-"), tp = timeStr.split(":")
        var d = new Date()
        if (dp.length === 3) d = new Date(parseInt(dp[0]), parseInt(dp[1]) - 1, parseInt(dp[2]))
        d.setHours(tp.length >= 1 ? parseInt(tp[0]) || 0 : 0, tp.length >= 2 ? parseInt(tp[1]) || 0 : 0, 0, 0)
        return d
    }

    // ── app-to-app intents: none. Scala answers the scala.* intents; Freequencies, a fork of Scala's
    // view, declares no `provides` and leaves them to Scala (docs/issues/01-fork-scala-app.md).

    // ── layout ───────────────────────────────────────────────────────────────
    Rectangle { anchors.fill: parent; color: root.cBase }

    // Stale-core warning: core + view are separate Basecamp packages, so a fresh view can run over an
    // old core that signs with the wrong identity. Warn loudly at the top rather than fail silently.
    Rectangle {
        id: staleCoreBanner
        visible: root.coreOutOfDate
        anchors { top: parent.top; left: parent.left; right: parent.right }
        height: visible ? bannerCol.implicitHeight + 18 : 0
        z: 9999
        color: root.cRed
        ColumnLayout {
            id: bannerCol
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 16; rightMargin: 16 }
            spacing: 1
            FText {
                text: Fq.t("⚠  Scala core is out of date") + (root.coreVer ? Fq.t(" (v") + root.coreVer + ")" : "")
                color: root.cCrust; font.pixelSize: 14; font.weight: Theme.typography.weightMedium
            }
            FText {
                Layout.fillWidth: true; wrapMode: Text.WordWrap
                text: Fq.t("Update the ‘scala’ package to ") + root.minCore + Fq.t("+ in Basecamp — until then, events may be signed with the wrong identity.")
                color: root.cCrust; font.pixelSize: 12
            }
        }
    }

    // Writes on a calendar bound to a Loam identity wait (unsigned, unpublished) while Loam is locked or
    // has no root. Say so, and say what to do — never drop or publish them silently.
    Rectangle {
        id: hdBanner
        visible: (root.hdSign.pending || 0) > 0 && (root.hdSign.error || "") !== ""
        anchors { top: staleCoreBanner.bottom; left: parent.left; right: parent.right }
        height: visible ? hdBannerT.implicitHeight + 16 : 0
        z: 9998
        color: "#3a2f1a"
        FText { id: hdBannerT
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 16; rightMargin: 16 }
            text: root.hdSignMessage(); color: root.cYellow; font.pixelSize: 13; wrapMode: Text.WordWrap }
    }

    // ── "starting soon" banner (in-app substitute for desktop notifications) ──
    property var soonOcc: null          // the imminent occurrence, or null
    property string soonText: ""        // "<title> starts in <N> min"
    property bool soonVisible: false
    property real dismissedOcc: -1      // occ timestamp the user dismissed
    property real notifiedOcc: -1       // occ timestamp last sent as a desktop notification
    // Honours each event's reminder (None / 10 min / 30 min / 1 hour / 1 day; default 10 min), like the
    // phone: the banner appears once now is within that lead of the start.
    function reminderLeadMs(ev) {
        var m = (ev && typeof ev.reminderMin === "number") ? ev.reminderMin : 10
        return Math.max(0, Math.min(1440, m)) * 60000
    }
    function soonLabel(ms) {
        var mins = Math.max(0, Math.round(ms / 60000))
        if (mins < 60) return "in " + mins + " min"
        if (mins < 24 * 60) { var h = Math.round(mins / 60); return "in " + h + " hour" + (h === 1 ? "" : "s") }
        return "tomorrow"
    }
    function computeSoon() {
        var now = Date.now()
        var occ = root.expandEvents(root.events, now, now + 1440 * 60000 + 60000)
        var best = null
        for (var i = 0; i < occ.length; i++) {
            var o = occ[i], lead = root.reminderLeadMs(o)
            if (o.allDay || lead === 0 || o.startTime < now || now < o.startTime - lead || o.occ === root.dismissedOcc) continue
            best = o; break
        }
        if (best) {
            root.soonText = (best.title || "(untitled)") + " starts " + root.soonLabel(best.startTime - now)
                + (root.soonLabel(best.startTime - now) === "tomorrow" ? " at " + Fq.fmtTime(new Date(best.startTime), "hh:mm") : "")
            root.soonOcc = best
            root.soonVisible = true
            // the same reminder on the desktop, once per occurrence (freequencies_core 0.4.0+)
            if (root.alertsDesktop && root.canDesktopNotify && root.notifiedOcc !== best.occ) { root.notifiedOcc = best.occ; root.desktopNotify(best.title || "Freequencies", root.soonText, "soon") }
        } else {
            root.soonOcc = best
            root.soonVisible = false
        }
    }

    Rectangle {
        id: soonBanner
        anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
        height: (root.soonVisible && root.soonText.length > 0) ? 40 : 0
        visible: height > 0
        clip: true
        color: root.cBlue
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Theme.spacing.medium; anchors.rightMargin: Theme.spacing.small
            spacing: Theme.spacing.small
            Rectangle { width: 8; height: 8; radius: 0; color: root.cBase; Layout.alignment: Qt.AlignVCenter }
            FText {
                text: root.soonText; color: root.cBase
                font.pixelSize: 13; font.weight: Theme.typography.weightMedium
                Layout.fillWidth: true; elide: Text.ElideRight; Layout.alignment: Qt.AlignVCenter
            }
            FText {
                text: "✕"; color: root.cBase; font.pixelSize: 14; Layout.alignment: Qt.AlignVCenter
                MouseArea {
                    anchors.fill: parent; anchors.margins: -6
                    onClicked: {
                        if (root.soonOcc) root.dismissedOcc = root.soonOcc.occ
                        root.soonVisible = false
                    }
                }
            }
        }
    }

    // Freequencies header (fq/Header.qml)
    Header {
        id: fqHeader
        overdue: Checklist.overdueCount(root.freqNights, root.nowTick)
        // the app's sections (ADR 0012): four tabs; Events and Community have a second row
        subTabs: root.group === "events" ? [{ k: "calendar", l: Fq.t("Calendar") }, { k: "reports", l: Fq.t("Reports") }]   // an event's plan opens from the event (ADR 0018)
               : root.group === "community" ? [{ k: "network", l: Fq.t("Network") }, { k: "resources", l: Fq.t("Resources") }]
               : root.group === "promo" ? [{ k: "promo", l: Fq.t("Asset creator") }, { k: "campaign", l: Fq.t("Campaign planner") },
                                           { k: "artistkit", l: Fq.t("Artist kit") + (artistKit.rvTodo > 0 ? "  (" + artistKit.rvTodo + ")" : "") }] : []
        subCur: root.section === "production" ? "calendar" : root.section
        onSubPicked: function (k) { if (k === "calendar") root.showCalendar(""); else root.section = k }
        onOverdueClicked: root.section = "home"
        NavTab { objectName: "tabHome"; text: Fq.t("Home"); active: root.group === "home"; onClicked: root.section = "home" }
        NavTab { objectName: "tabEvents"; text: Fq.t("Events"); active: root.group === "events"; onClicked: if (root.group !== "events") root.showCalendar("") }
        NavTab { objectName: "tabPromo"; text: Fq.t("Promo"); active: root.group === "promo"; onClicked: if (root.group !== "promo") root.section = "promo" }
        NavTab { objectName: "tabCommunity"; text: Fq.t("Community"); active: root.group === "community"; onClicked: if (root.group !== "community") root.section = "network" }
        Item { implicitWidth: 10 }
        Rectangle {   // alerts (ADR 0015): what changed for me; the count is what I haven't seen
            objectName: "alertsButton"
            implicitWidth: alT.implicitWidth + 20; implicitHeight: 32; color: alMA.containsMouse ? Fq.surface2 : "transparent"; border.width: 1; border.color: root.alertUnread > 0 ? Fq.lime : Fq.line
            FText { id: alT; anchors.centerIn: parent; text: root.alertUnread > 0 ? Fq.t("ALERTS %1", [root.alertUnread]) : Fq.t("ALERTS"); color: root.alertUnread > 0 ? Fq.lime : Fq.sub; font.pixelSize: 12; font.bold: root.alertUnread > 0; font.letterSpacing: 1.2 }
            MouseArea { id: alMA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: alertsPopup.show() }
        }
        FqButton { text: Fq.t("+ Event"); primary: true; onClicked: root.openQuickNight() }
        Rectangle {   // HELP: emergency numbers, tonight's on-call contact and lawyer, your rights
            objectName: "helpButton"
            implicitWidth: helpT.implicitWidth + 26; implicitHeight: 34; color: helpMA.containsMouse ? Fq.red : "transparent"
            border.width: Fq.bw; border.color: Fq.red
            MText { id: helpT; anchors.centerIn: parent; text: Fq.t("HELP"); caps: true; color: helpMA.containsMouse ? Fq.ink : Fq.red; font.bold: true; font.pixelSize: 11 }
            MouseArea { id: helpMA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: helpPopup.open() }
        }
        Item { implicitWidth: 6 }
        MText {   // PRIVACY (ADR 0021): what this computer asks other websites for, and who sees what
            objectName: "privacyButton"
            text: Fq.t("PRIVACY"); font.pixelSize: 11; color: prMA.containsMouse ? Fq.lime : Fq.faint; font.underline: prMA.containsMouse
            MouseArea { id: prMA; anchors.fill: parent; anchors.margins: -5; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: privacyPopup.open() }
        }
        Item { implicitWidth: 6 }
        Row {   // language: EN | PT (compact, top right)
            spacing: 6
            Repeater {
                model: ["en", "pt"]
                delegate: MText {
                    required property var modelData
                    objectName: "lang_" + modelData
                    text: modelData.toUpperCase(); font.pixelSize: 11; font.bold: Fq.lang === modelData
                    color: Fq.lang === modelData ? Fq.lime : Fq.faint; font.underline: lm.containsMouse
                    MouseArea { id: lm; anchors.fill: parent; anchors.margins: -5; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Fq.setLang(modelData) }
                }
            }
        }
        anchors.top: soonBanner.bottom; anchors.left: parent.left; anchors.right: parent.right
    }
    HelpPopup { id: helpPopup; app: root }
    AlertsPopup { id: alertsPopup; app: root }
    PrivacyPopup { id: privacyPopup; app: root }
    PeoplePopup { id: peoplePopup; app: root }
    property alias dlgHelp: helpPopup
    property alias dlgPeople: peoplePopup
    property alias dlgJoin: joinPopup
    property alias joinText: joinLink.text

    // Skin switcher, bottom right: Classic · 8-bit (remembered)
    Row {
        id: skinRow
        z: 9000; spacing: 10
        anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 8
        opacity: skinHover.hovered ? 1 : 0.55
        HoverHandler { id: skinHover }
        Repeater {
            model: [{ k: "classic", l: "Classic" }, { k: "pixel", l: "8-bit" }]
            delegate: MText { required property var modelData; objectName: "skin_" + modelData.k
                text: Fq.t(modelData.l); font.pixelSize: 10; font.bold: Fq.skin === modelData.k
                color: Fq.skin === modelData.k ? Fq.lime : (skm.containsMouse ? Fq.text : Fq.faint)
                MouseArea { id: skm; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Fq.setSkin(modelData.k) } }
        }
    }
    function setSkin(k) { Fq.setSkin(k) }     // also used by the preview
    Shortcut { sequence: "Ctrl+Shift+D"; onActivated: root.openDiag() }   // diagnostics (was a "debug" link in the sidebar)

    // The quick new-night form (name, date, venue, times, line-up; more details optional).
    property alias dlgQuickNight: quickNight
    NewNightPopup { id: quickNight; app: root }
    ListingPopup { id: listingPopup; app: root }

    // 3 resizable panes: calendars | month | agenda. Drag the dividers to resize.
    // Home and Production: full-width pages over the calendar's panes.
    HomeView {
        id: homeView
        visible: root.section === "home"; app: root
        anchors.top: fqHeader.bottom; anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
    }
    ProductionView {
        id: productionView
        visible: root.section === "production"; app: root
        anchors.top: fqHeader.bottom; anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
    }

    // Network (venues now; gear, crew pool and polls next), Resources (funding; legal toolkit next), Reports
    Rectangle {
        id: networkPage
        visible: root.section === "network"; color: Fq.ground
        anchors.top: fqHeader.bottom; anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        NetworkView { id: networkView; anchors.fill: parent; anchors.margins: 20; app: root }
    }
    Rectangle {
        id: resourcesPage
        visible: root.section === "resources"; color: Fq.ground
        anchors.top: fqHeader.bottom; anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        ResourcesView { id: resourcesView; anchors.fill: parent; app: root }
    }
    ReportsView {
        id: reportsView
        visible: root.section === "reports"; app: root
        anchors.top: fqHeader.bottom; anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
    }
    PromoView {
        id: promoView
        visible: root.section === "promo"; app: root
        anchors.top: fqHeader.bottom; anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
    }
    ArtistKitView {
        id: artistKit
        visible: root.section === "artistkit"; app: root
        anchors.top: fqHeader.bottom; anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        onMakeFreeDates: function (lines) { promoView.openFreeDates(lines); root.section = "promo" }
    }
    CampaignView {
        id: campaignView
        visible: root.section === "campaign"; app: root
        anchors.top: fqHeader.bottom; anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        onMakeAsset: function (nid, tpl, who) { promoView.openFor(nid, tpl, who); root.section = "promo" }
    }

    SplitView {
        visible: root.section === "calendar"
        anchors.top: fqHeader.bottom; anchors.left: parent.left
        anchors.right: parent.right; anchors.bottom: parent.bottom
        orientation: Qt.Horizontal
        // thin, quiet dividers (the default handle was a bright grey bar); brighter while dragged
        handle: Rectangle {
            implicitWidth: 5; color: Fq.ground
            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 1; height: parent.height
                color: SplitHandle.pressed || SplitHandle.hovered ? Fq.lime : Fq.line }
        }

        // ── pane 1: calendars sidebar ──────────────────────────────────────
        Rectangle {
            SplitView.preferredWidth: 240
            SplitView.minimumWidth: 170
            color: root.cMantle
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Theme.spacing.medium
                spacing: Theme.spacing.small

                DText { text: (Fq.t("Calendars")).toUpperCase(); color: root.cText; size: 30 }

                Rectangle {
                    Layout.fillWidth: true; height: 36; radius: 0
                    color: root.filterCalId === "" ? root.cSurface : (allCalMA.containsMouse ? root.cBase : "transparent")
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: Theme.spacing.small; anchors.rightMargin: Theme.spacing.small; spacing: Theme.spacing.small
                        Rectangle { width: 10; height: 10; radius: 0; color: root.cFaint }
                        FText { text: Fq.t("All calendars"); color: root.cText; font.pixelSize: 14; Layout.fillWidth: true; elide: Text.ElideRight }
                    }
                    MouseArea { id: allCalMA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.filterCalId = "" }
                }

                ListView {
                    Layout.fillWidth: true; Layout.fillHeight: true; clip: true
                    model: root.freqCals                       // Freequencies calendars; the others below (#5)
                    spacing: 2
                    delegate: Rectangle {
                        id: calRow
                        width: ListView.view.width
                        height: (modelData.description && modelData.description.length > 0) ? 50 : 36
                        radius: 0
                        color: root.filterCalId === modelData.id ? root.cSurface : (calRowMA.containsMouse ? root.cBase : "transparent")
                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: Theme.spacing.small; anchors.rightMargin: Theme.spacing.small; spacing: Theme.spacing.small
                            // Tap the dot to show/hide this calendar in the combined views (local only).
                            Rectangle {
                                width: 14; height: 14; radius: 0; Layout.alignment: Qt.AlignVCenter
                                color: root.calHidden(modelData.id) ? "transparent" : root.calColor(modelData.id)
                                border.width: root.calHidden(modelData.id) ? 2 : 0; border.color: root.cSub
                                MouseArea { anchors.fill: parent; anchors.margins: -3; cursorShape: Qt.PointingHandCursor
                                    onClicked: root.toggleCalVisible(modelData.id) }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true; Layout.alignment: Qt.AlignVCenter; spacing: 1
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 4
                                    FText { text: modelData.name || Fq.t("(unnamed)"); color: root.calHidden(modelData.id) ? root.cSub : root.cText; font.pixelSize: 14; Layout.fillWidth: true; elide: Text.ElideRight }
                                    // 🔑 = this calendar is signed with a Keycard, so every edit needs a card tap.
                                    FText { visible: root.calIsKeycard(modelData.id); text: "🔑"; font.pixelSize: 12; Layout.alignment: Qt.AlignVCenter }
                                }
                                FText {
                                    visible: !!modelData.description && modelData.description.length > 0
                                    text: modelData.description || ""
                                    color: root.cFaint; font.pixelSize: 12; Layout.fillWidth: true; elide: Text.ElideRight
                                }
                            }
                            FText {
                                text: "⚙"; color: root.cSub; font.pixelSize: 14; Layout.alignment: Qt.AlignVCenter
                                MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: root.openCalSettings(modelData) }
                            }
                            FText {
                                text: "✕"; color: root.cFaint; font.pixelSize: 14; Layout.alignment: Qt.AlignVCenter
                                MouseArea {
                                    anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor
                                    onClicked: root.confirmDeleteCalendar(modelData)
                                }
                            }
                        }
                        MouseArea { id: calRowMA; anchors.fill: parent; z: -1; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.filterCalId = modelData.id }
                    }
                }

                LisboaPanel { app: root; Layout.fillWidth: true }
                OtherCalendars { app: root; Layout.fillWidth: true }

                // Field filter (every view): enum values and yes/no fields of the shown calendars.
                ColumnLayout {
                    visible: root.fieldChoices.length > 0
                    Layout.fillWidth: true; Layout.topMargin: Theme.spacing.small; spacing: 6
                    RowLayout {
                        Layout.fillWidth: true
                        FText { text: Fq.t("Filter"); color: root.cFaint; font.pixelSize: 12; Layout.fillWidth: true }
                        FText { visible: !!root.activeFilter; text: Fq.t("clear"); color: root.cBlue; font.pixelSize: 12
                            MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: root.fieldFilter = null } }
                    }
                    Flow {
                        Layout.fillWidth: true; spacing: 6
                        Repeater {
                            model: root.fieldChoices
                            delegate: Rectangle {
                            required property var modelData
                            readonly property bool on: !!root.activeFilter && root.activeFilter.key === modelData.key && root.activeFilter.value === modelData.value
                            height: 26; radius: 0; width: Math.min(200, chipLblF.implicitWidth + 20)
                            color: on ? root.cSurface : "transparent"; border.width: 1; border.color: on ? root.cBlue : root.cSurface2
                            FText { id: chipLblF; textFormat: Text.PlainText; anchors.centerIn: parent; width: Math.min(implicitWidth, parent.width - 16); elide: Text.ElideRight
                                text: Fq.t(modelData.label); color: parent.on ? root.cBlue : root.cSub; font.pixelSize: 12 }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.fieldFilter = parent.on ? null : { key: modelData.key, value: modelData.value } }
                        }
                        }
                    }
                }

                Rectangle {
                    visible: !!root.homeCal
                    Layout.fillWidth: true; implicitHeight: 34; radius: 0; Layout.topMargin: Fq.s2
                    color: peopleMA.containsMouse ? root.cSurface2 : root.cSurface; border.width: 1; border.color: Fq.rule
                    MText { anchors.centerIn: parent; text: root.canInvite ? Fq.t("People · invite") : Fq.t("People"); caps: true; color: root.cText }
                    MouseArea { id: peopleMA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: peoplePopup.open() }
                }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 34; radius: 0
                    color: newCalMA.containsMouse ? root.cSurface2 : root.cSurface; border.width: 1; border.color: Fq.rule
                    MText { anchors.centerIn: parent; text: Fq.t("+ New calendar"); caps: true; color: root.cText }
                    MouseArea { id: newCalMA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: newCalPopup.open() }
                }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 34; radius: 0
                    color: joinMA.containsMouse ? root.cSurface : "transparent"
                    border.width: 1; border.color: Fq.rule
                    MText { anchors.centerIn: parent; text: Fq.t("Join with an invite"); caps: true; color: root.cSub }
                    MouseArea { id: joinMA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: joinPopup.open() }
                }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 34; radius: 0
                    color: idsMA.containsMouse ? root.cSurface : "transparent"
                    border.width: 1; border.color: Fq.rule
                    MText { anchors.centerIn: parent; text: Fq.t("Who you are"); caps: true; color: root.cSub }
                    MouseArea { id: idsMA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.openWhoYouAre() }
                }
            }
        }

        // ── pane 2: month ──────────────────────────────────────────────────
        Rectangle {
            SplitView.fillWidth: true
            SplitView.minimumWidth: 380
            color: root.cBase
            ColumnLayout {
            anchors.fill: parent
            spacing: 0

            RowLayout {
                Layout.fillWidth: true
                Layout.margins: Theme.spacing.medium
                spacing: Theme.spacing.small
                Rectangle {
                    implicitWidth: 32; implicitHeight: 32; radius: 0
                    color: navPrev.containsMouse ? root.cSurface : "transparent"; border.width: 1; border.color: Fq.rule
                    MText { anchors.centerIn: parent; text: "←"; color: root.cText; font.pixelSize: 14 }
                    MouseArea { id: navPrev; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: root.goPrev() }
                }
                Rectangle {
                    implicitWidth: 32; implicitHeight: 32; radius: 0
                    color: navNext.containsMouse ? root.cSurface : "transparent"; border.width: 1; border.color: Fq.rule
                    MText { anchors.centerIn: parent; text: "→"; color: root.cText; font.pixelSize: 14 }
                    MouseArea { id: navNext; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: root.goNext() }
                }
                DText {
                    text: (root.calMode === "week" ? root.weekLabel(root.selectedDay)
                        : root.calMode === "board" ? root.boardLabel(root.selectedDay)
                        : root.calMode === "timeline" ? "Timeline"
                        : root.calMode === "day" ? Fq.fmtDate(root.selectedDay, "dddd, MMMM d")
                        : root.monthNames[root.viewMonth.getMonth()] + " " + root.viewMonth.getFullYear()).toUpperCase()
                    color: root.cText; size: 34
                    Layout.leftMargin: 4
                }
                // Month / Week segmented toggle
                Rectangle {
                    implicitWidth: modeRow.implicitWidth + 6; implicitHeight: 32; radius: 0
                    color: "transparent"; border.width: 1; border.color: Fq.rule; Layout.leftMargin: 10
                    Row {
                        id: modeRow; anchors.centerIn: parent; spacing: 2
                        Repeater {
                            model: [{ m: "month", t: "Month" }, { m: "week", t: "Week" }, { m: "board", t: "Board" }]   // Freequencies: + board (#9); Day and Timeline hidden (ADR 0018), their code kept
                            Rectangle {
                                width: segT.implicitWidth + 18; height: 26; radius: 0
                                color: root.calMode === modelData.m ? root.cBlue : "transparent"
                                MText { id: segT; anchors.centerIn: parent; text: Fq.t(modelData.t); caps: true
                                    color: root.calMode === modelData.m ? root.cCrust : root.cSub; font.bold: root.calMode === modelData.m }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.calMode = modelData.m }
                            }
                        }
                    }
                }
                Rectangle {
                    implicitWidth: todayT.implicitWidth + 26; implicitHeight: 32; radius: 0
                    color: todayMA.containsMouse ? root.cSurface : "transparent"
                    border.width: 1; border.color: Fq.rule
                    Layout.leftMargin: 4
                    MText { id: todayT; anchors.centerIn: parent; text: Fq.t("Today"); caps: true; color: root.cSub }
                    MouseArea { id: todayMA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { var n = new Date(); root.viewMonth = n; root.selectedDay = n } }
                }
                Item { Layout.fillWidth: true }
                // Freequencies (#24): Debug and + Night live in the app header, so the grid gets the width.
            }

            // filters and colours fold away (they were three rows of chips above the grid); the legend stays
            RowLayout {
                Layout.fillWidth: true; Layout.leftMargin: Theme.spacing.medium; Layout.rightMargin: Theme.spacing.medium; spacing: 6
                    // filters and colours fold away (they were three rows of chips above the grid)
                    Rectangle {
                        objectName: "filtersToggle"
                        readonly property int n: Filters.count(root.nightFilter)
                        implicitWidth: filT.implicitWidth + 22; implicitHeight: 26
                        color: root.showFilters || n ? Fq.surface2 : (filMA.containsMouse ? root.cSurface : "transparent")
                        border.width: 1; border.color: n ? Fq.lime : Fq.rule
                        MText { id: filT; anchors.centerIn: parent; caps: true; color: parent.n ? Fq.text : root.cSub
                            text: (parent.n ? Fq.t("Filters (%1)", [parent.n]) : Fq.t("Filters")) + (root.showFilters ? "  ▴" : "  ▾") }
                        MouseArea { id: filMA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.showFilters = !root.showFilters }
                    }
                    Link { visible: !Filters.isEmpty(root.nightFilter); text: Fq.t("clear filters"); Layout.leftMargin: 6; onClicked: root.nightFilter = Filters.empty() }
                    Item { Layout.fillWidth: true }
                    Repeater {
                        model: root.legend
                        delegate: Row { required property var modelData; spacing: 5
                            Rectangle { width: 6; height: 6; color: modelData.color; anchors.verticalCenter: parent.verticalCenter }
                            MText { text: Fq.t(modelData.label); caps: true; color: Fq.faint; anchors.verticalCenter: parent.verticalCenter; rightPadding: 8 } }
                    }
            }
            ColourBar { visible: root.showFilters; legend: false; app: root; Layout.fillWidth: true; Layout.leftMargin: Theme.spacing.medium; Layout.rightMargin: Theme.spacing.medium }
            FilterBar { visible: root.showFilters; app: root; Layout.fillWidth: true; Layout.leftMargin: Theme.spacing.medium; Layout.rightMargin: Theme.spacing.medium; Layout.bottomMargin: 6 }

            RowLayout {
                visible: root.calMode === "month"
                Layout.fillWidth: true; Layout.leftMargin: Theme.spacing.medium; Layout.rightMargin: Theme.spacing.medium; Layout.topMargin: 10; spacing: -1
                Repeater {
                    model: root.weekDays
                    MText { text: modelData; caps: true; color: root.cFaint; leftPadding: 8; Layout.fillWidth: true; Layout.preferredWidth: 1 }
                }
            }

            GridLayout {
                id: grid
                visible: root.calMode === "month"
                Layout.fillWidth: true; Layout.fillHeight: true   // month fills the pane now
                Layout.leftMargin: Theme.spacing.medium; Layout.rightMargin: Theme.spacing.medium
                Layout.topMargin: 4; Layout.bottomMargin: Theme.spacing.medium
                columns: 7; rowSpacing: -1; columnSpacing: -1   // one ruled grid: neighbours share their lines

                Repeater {
                    model: 42
                    delegate: Rectangle {
                        id: cell
                        Layout.fillWidth: true; Layout.fillHeight: true
                        radius: 0
                        property date cellDate: {
                            var first = new Date(root.viewMonth.getFullYear(), root.viewMonth.getMonth(), 1)
                            var offset = (first.getDay() + 6) % 7
                            return new Date(first.getFullYear(), first.getMonth(), 1 - offset + index)
                        }
                        property bool inMonth: cellDate.getMonth() === root.viewMonth.getMonth()
                        property bool isToday: root.sameDay(cellDate, new Date())
                        property bool isSel: root.sameDay(cellDate, root.selectedDay)
                        readonly property int cap: Math.max(1, Math.floor((height - 36) / 25))
                        z: isSel ? 1 : 0
                        color: isSel ? root.cSurface : (cellMA.containsMouse ? root.cMantle : (inMonth ? "transparent" : Qt.rgba(Fq.text.r, Fq.text.g, Fq.text.b, Fq.skin === "pixel" ? 0.03 : 0.012)))
                        border.width: 1
                        border.color: isSel ? root.cBlue : root.cLine

                        Column {
                            z: 2   // Freequencies: night cards sit above the cell's own click area
                            anchors.left: parent.left; anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 7; spacing: 3
                            // today = a filled accent circle behind the date (Google-style); else a plain number
                            Rectangle {
                                width: 22; height: 22; radius: 0
                                color: cell.isToday ? root.cLime : "transparent"
                                MText {
                                    anchors.centerIn: parent
                                    text: cell.cellDate.getDate()
                                    color: cell.isToday ? root.cCrust : (cell.inMonth ? root.cText : root.cFaint)
                                    font.pixelSize: 12
                                    font.bold: cell.isToday
                                }
                            }
                            // Freequencies (#6): the nights themselves, not dots; "+N more" opens the week.
                            Repeater {
                                model: { var xs = root.nightsOnDay(cell.cellDate); return xs.length > cell.cap ? xs.slice(0, cell.cap - 1) : xs }
                                delegate: NightCard { required property var modelData; app: root; occ: modelData; compact: true; width: cell.width - 14 }
                            }
                            FText {
                                readonly property int n: root.nightsOnDay(cell.cellDate).length
                                visible: n > cell.cap; text: "+" + (n - cell.cap + 1) + Fq.t(" more"); color: root.cAcid; font.pixelSize: 12
                                MouseArea { anchors.fill: parent; anchors.margins: -3; cursorShape: Qt.PointingHandCursor
                                    onClicked: { root.selectedDay = cell.cellDate; root.calMode = "week" } }
                            }
                        }
                        FText {   // Freequencies: the day's weather in Lisbon (next 16 days)
                            readonly property var wd: root.dayWeather(cell.cellDate)
                            visible: !!wd; z: 2
                            anchors.top: parent.top; anchors.right: parent.right; anchors.topMargin: 9; anchors.rightMargin: 7
                            text: wd ? wd.icon + (wd.tMax !== null ? " " + wd.tMax + "°" : "") : ""
                            color: wd && wd.wet ? Fq.warn : root.cFaint; font.pixelSize: 11
                            ToolTip.visible: wtMA.containsMouse; ToolTip.delay: 400
                            ToolTip.text: wd ? Fq.t(wd.label) + (wd.tMin !== null ? " · " + wd.tMin + "–" + wd.tMax + "°C" : "") + (wd.pop !== null ? " · " + Fq.t("rain %1%", [wd.pop]) : "") + " · Lisboa" : ""
                            MouseArea { id: wtMA; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton }
                        }
                        MouseArea { id: cellMA; anchors.fill: parent; hoverEnabled: true; onClicked: root.selectedDay = cell.cellDate }
                        DropArea {
                            anchors.fill: parent
                            onEntered: cell.color = root.cSurface2
                            onExited: if (!cell.isSel) cell.color = "transparent"
                            onDropped: function (drop) {
                                if (!cell.isSel) cell.color = "transparent"
                                if (drop.source && drop.source.dragEv) root.moveEventToDay(drop.source.dragEv, cell.cellDate)
                            }
                        }
                    }
                }
            }

            // ── week grid: 7 day-columns, each listing its events (plan a week of nights) ──
            RowLayout {
                visible: root.calMode === "week"
                Layout.fillWidth: true; Layout.fillHeight: true
                Layout.leftMargin: Theme.spacing.medium; Layout.rightMargin: Theme.spacing.medium
                Layout.topMargin: 4; Layout.bottomMargin: Theme.spacing.medium; spacing: 4
                Repeater {
                    model: root.calMode === "week" ? root.weekDaysOf(root.selectedDay) : []
                    Rectangle {
                        Layout.fillWidth: true; Layout.fillHeight: true; radius: 0
                        property bool isToday: root.sameDay(modelData, new Date())
                        property bool isSel: root.sameDay(modelData, root.selectedDay)
                        color: isSel ? root.cSurface : root.cMantle
                        border.width: isSel ? 1 : 0; border.color: root.cBlue
                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 6; spacing: 4
                            RowLayout {
                                Layout.fillWidth: true; spacing: 4
                                FText { text: root.weekDays[index]; color: root.cSub; font.pixelSize: 12; font.weight: Theme.typography.weightMedium }
                                Item { Layout.fillWidth: true }
                                FText { readonly property var wd: root.dayWeather(modelData); visible: !!wd; font.pixelSize: 12
                                    color: wd && wd.wet ? Fq.warn : root.cFaint; text: wd ? wd.icon + (wd.tMax !== null ? " " + wd.tMax + "°" : "") : "" }
                                Rectangle {
                                    width: 20; height: 20; radius: 0; color: isToday ? root.cLime : "transparent"
                                    FText { anchors.centerIn: parent; text: modelData.getDate(); color: isToday ? root.cCrust : root.cText; font.pixelSize: 12; font.weight: isToday ? Theme.typography.weightMedium : Font.Normal }
                                }
                            }
                            Rectangle { Layout.fillWidth: true; height: 1; color: root.cSurface2 }
                            ListView {
                                Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 3
                                model: root.eventsOnDay(modelData)
                                // Freequencies (#6): full night cards
                                delegate: NightCard { required property var modelData; app: root; occ: modelData; width: ListView.view.width }
                            }
                            FText {
                                text: "+"; color: root.cFaint; font.pixelSize: 16; Layout.alignment: Qt.AlignHCenter
                                MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor
                                    onClicked: { root.selectedDay = modelData; root.openNewEvent() } }
                            }
                        }
                        MouseArea { anchors.fill: parent; z: -1; onClicked: root.selectedDay = modelData }
                        // Freequencies (#7): drop a night on a week column to move it there.
                        DropArea {
                            anchors.fill: parent
                            Rectangle { anchors.fill: parent; color: "transparent"; border.width: 2; border.color: root.cLime; visible: parent.containsDrag }
                            onDropped: function (drop) { if (drop.source && drop.source.dragEv) root.moveEventToDay(drop.source.dragEv, modelData) }
                        }
                    }
                }
            }

            // ── Freequencies board (#9): lanes by venue / status / calendar ──
            BoardView {
                visible: root.calMode === "board"
                app: root
                Layout.fillWidth: true; Layout.fillHeight: true
                Layout.leftMargin: Theme.spacing.medium; Layout.rightMargin: Theme.spacing.medium; Layout.bottomMargin: Theme.spacing.medium
            }

            // ── Freequencies timeline (#23) ──
            TimelineView {
                visible: root.calMode === "timeline"
                app: root
                Layout.fillWidth: true; Layout.fillHeight: true
                Layout.leftMargin: Theme.spacing.medium; Layout.rightMargin: Theme.spacing.medium; Layout.bottomMargin: Theme.spacing.medium
            }

            // ── day timeline: all-day band + hour-bucketed schedule for the selected day ──
            ColumnLayout {
                visible: root.calMode === "day"
                Layout.fillWidth: true; Layout.fillHeight: true
                Layout.leftMargin: Theme.spacing.medium; Layout.rightMargin: Theme.spacing.medium
                Layout.topMargin: 4; Layout.bottomMargin: Theme.spacing.medium; spacing: 6

                Flow {
                    Layout.fillWidth: true; spacing: 6
                    visible: root.calMode === "day" && root.dayAllDay(root.selectedDay).length > 0
                    Repeater {
                        model: root.calMode === "day" ? root.dayAllDay(root.selectedDay) : []
                        delegate: Rectangle {
                            radius: 0; color: root.cSurface; border.width: 1; border.color: root.cSurface2
                            implicitWidth: adRow.implicitWidth + 16; height: 30
                            Row {
                                id: adRow; anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 8; spacing: 6
                                Rectangle { width: 3; height: 16; radius: 0; color: root.evColor(modelData); anchors.verticalCenter: parent.verticalCenter }
                                FText { text: root.clashMark(modelData) + root.rsvpMark(modelData) + (modelData.title || Fq.t("(untitled)")); color: root.myRsvpOf(modelData) === "no" ? root.cSub : root.cText; font.strikeout: root.myRsvpOf(modelData) === "no"; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.openNight(modelData) }
                        }
                    }
                }

                Flickable {
                    Layout.fillWidth: true; Layout.fillHeight: true; clip: true
                    contentHeight: hourCol.height; boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar {}
                    Column {
                        id: hourCol; width: parent.width; spacing: 0
                        Repeater {
                            model: root.calMode === "day" ? root.dayTimeline(root.selectedDay) : []
                            delegate: Row {
                                width: hourCol.width; spacing: 8
                                property var rowItems: modelData.items
                                property bool nowHour: root.sameDay(root.selectedDay, new Date()) && new Date().getHours() === modelData.hour
                                FText { width: 46; text: root.hh(modelData.hour); color: parent.nowHour ? root.cLime : root.cSub; font.pixelSize: 12; topPadding: 8; font.weight: parent.nowHour ? Theme.typography.weightBold : Font.Normal }
                                Column {
                                    width: hourCol.width - 54; spacing: 6; topPadding: 6; bottomPadding: 6
                                    Rectangle { width: parent.width; height: 1; color: root.cSurface2 }
                                    Repeater {
                                        model: rowItems
                                        delegate: Rectangle {
                                            width: parent.width; radius: 0; color: evMA2.containsMouse ? root.cSurface2 : root.cSurface
                                            border.width: 1; border.color: root.cSurface2
                                            implicitHeight: evCol2.implicitHeight + 16
                                            Rectangle { anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.margins: 6; width: 3; radius: 0; color: root.evColor(modelData) }
                                            Column {
                                                id: evCol2
                                                anchors.left: parent.left; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                                anchors.leftMargin: 16; anchors.rightMargin: 10; spacing: 2
                                                FText { text: root.clashMark(modelData) + root.rsvpMark(modelData) + (modelData.title || Fq.t("(untitled)")); color: root.myRsvpOf(modelData) === "no" ? root.cSub : root.cText; font.strikeout: root.myRsvpOf(modelData) === "no"; font.pixelSize: 14; font.weight: Theme.typography.weightMedium; elide: Text.ElideRight; width: parent.width }
                                                FText { text: root.fmtTime(modelData.startTime) + " – " + root.fmtTime(modelData.endTime) + (modelData.location ? " · " + modelData.location : ""); color: root.cSub; font.pixelSize: 12; elide: Text.ElideRight; width: parent.width }
                                            }
                                            MouseArea { id: evMA2; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.openNight(modelData) }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            }
        }

        // ── pane 3: agenda (resizable); the open night covers it (Freequencies #8) ──
        Rectangle {
            SplitView.preferredWidth: 400
            SplitView.minimumWidth: 300
            color: root.cMantle
            NightPanel { app: root; anchors.fill: parent; z: 10; visible: root.selNight !== null }
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Theme.spacing.medium
                spacing: Theme.spacing.small

                // Search — matches title/location/notes/calendar/fields across ALL dates; when filled,
                // the list below shows results (with each event's date) instead of the selected day.
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 34; radius: 0
                    color: root.cBase; border.width: 1; border.color: searchField.activeFocus ? root.cBlue : Fq.rule
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 6; spacing: 6
                        MText { text: ">_"; color: Fq.lime }
                        TextField {
                            id: searchField
                            Layout.fillWidth: true; placeholderText: Fq.t("Search events…")
                            color: root.cText; font.pixelSize: 13; font.family: Fq.body; placeholderTextColor: Fq.faint; background: Item {}
                            onTextChanged: root.searchQuery = text
                        }
                        FText {
                            visible: root.searchQuery.length > 0; text: "✕"; color: root.cSub; font.pixelSize: 13
                            MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: { searchField.text = ""; root.searchQuery = "" } }
                        }
                    }
                }
                // Date range for search results (defaults to ±1 year until one is picked).
                Flow {
                    visible: root.searching
                    Layout.fillWidth: true; spacing: 6
                    Repeater {
                        model: root.ranges
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool on: root.effectiveRange === modelData.id
                            height: 26; radius: 0; width: Math.min(160, chipLblR.implicitWidth + 20)
                            color: on ? root.cSurface : "transparent"; border.width: 1; border.color: on ? root.cBlue : root.cSurface2
                            FText { id: chipLblR; textFormat: Text.PlainText; anchors.centerIn: parent; width: Math.min(implicitWidth, parent.width - 16); elide: Text.ElideRight
                                text: Fq.t(modelData.label); color: parent.on ? root.cBlue : root.cSub; font.pixelSize: 12 }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.rangeId = modelData.id; root.rangePicked = true } }
                        }
                    }
                }
                MText {
                    text: root.searching ? (Fq.t("for “") + root.searchQuery.trim() + "”") : Fq.fmtDate(root.selectedDay, "dddd")
                    caps: !root.searching; color: root.cFaint; elide: Text.ElideRight; Layout.fillWidth: true; Layout.topMargin: Fq.s2
                }
                DText {
                    text: (root.searching ? (root.searchResults.length + Fq.t(" result") + (root.searchResults.length === 1 ? "" : "s")) : Fq.fmtDate(root.selectedDay, "d MMMM yyyy")).toUpperCase()
                    color: root.cText; size: 30; Layout.topMargin: -4
                }
                Rectangle { Layout.fillWidth: true; height: 1; color: Fq.line }

                Item {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    ListView {
                        id: dayList
                        anchors.fill: parent; clip: true
                        model: root.searching ? root.searchResults : root.eventsOnDay(root.selectedDay)
                        spacing: Theme.spacing.small
                        delegate: Rectangle {
                            width: dayList.width; implicitHeight: Math.max(62, cardCol.implicitHeight + 2 * Theme.spacing.small); radius: 0
                            color: evMA.containsMouse ? root.cSurface2 : root.cSurface
                            RowLayout {
                                anchors.fill: parent; anchors.margins: Theme.spacing.small; spacing: Theme.spacing.small
                                Rectangle { width: 4; height: 42; radius: 0; color: root.evColor(modelData); Layout.alignment: Qt.AlignTop; Layout.topMargin: 2 }
                                ColumnLayout {
                                    id: cardCol
                                    Layout.fillWidth: true; spacing: 2
                                    FText { text: root.clashMark(modelData) + root.rsvpMark(modelData) + (modelData.title || Fq.t("(untitled)")); color: root.myRsvpOf(modelData) === "no" ? root.cSub : root.cText; font.strikeout: root.myRsvpOf(modelData) === "no"; font.pixelSize: 14; font.weight: Theme.typography.weightMedium; elide: Text.ElideRight; Layout.fillWidth: true }
                                    FText {
                                        text: (root.searching ? Fq.fmtDate(new Date(modelData.startTime), "ddd MMM d") + " · " : "") + root.fmtTime(modelData.startTime) + " – " + root.fmtTime(modelData.endTime)
                                        color: root.cSub; font.pixelSize: 12; elide: Text.ElideRight; Layout.fillWidth: true
                                    }
                                    FText {
                                        text: root.calName(modelData.calendarId); visible: text.length > 0
                                        color: root.calColor(modelData.calendarId); font.pixelSize: 12; elide: Text.ElideRight; Layout.fillWidth: true
                                    }
                                    Flow {
                                        visible: root.fieldValues(modelData).length > 0
                                        Layout.fillWidth: true; Layout.topMargin: 1; spacing: 4
                                        Repeater {
                                            model: root.fieldValues(modelData)
                                            Rectangle {
                                                width: badgeT.implicitWidth + 12; height: 16; radius: 0; color: root.cSurface2
                                                FText { id: badgeT; anchors.centerIn: parent; text: Fq.t(modelData); color: root.cText; font.pixelSize: 12 }
                                            }
                                        }
                                    }
                                }
                            }
                            MouseArea {
                                id: evMA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                property bool dragging: false; property real px: 0; property real py: 0
                                onPressed: function (m) { px = m.x; py = m.y; dragging = false }
                                onPositionChanged: function (m) {
                                    if (!pressed) return
                                    if (!dragging && (Math.abs(m.x - px) + Math.abs(m.y - py)) < 8) return
                                    if (!dragging) { dragging = true; dragProxy.dragEv = modelData; dragProxy.visible = true }
                                    var gp = mapToItem(root, m.x, m.y)
                                    dragProxy.x = gp.x - dragProxy.width / 2; dragProxy.y = gp.y - dragProxy.height / 2
                                }
                                onReleased: function (m) {
                                    if (dragging) { dragProxy.Drag.drop(); dragProxy.visible = false; dragProxy.dragEv = null; dragging = false }
                                    else root.openNight(modelData)
                                }
                            }
                        }
                    }
                    FText {
                        anchors.centerIn: parent; width: parent.width - 20
                        visible: dayList.count === 0
                        text: root.searching ? Fq.t("No events match your search.") : Fq.t("No events on this day.\nClick “+ Event” to add one.")
                        horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                        color: root.cFaint; font.pixelSize: 13
                    }
                }
            }
        }
    }

    // ── event editor popup ─────────────────────────────────────────────────
    property var editingEvent: null       // null = creating
    property var editingOcc: null         // the occurrence that was opened (for clash warnings)
    property string editCalId: ""
    property string lastCalId: ""           // remember last calendar an event was created in → preselect it
    property var evCals: []                 // cached writable-calendar list for the event modal's picker (stable → currentIndex resolves)
    // Two-rule permissions (mirror the fold): owner/editors do anything; viewers read-only;
    // everyone else may ADD iff Open, and edit/delete only the events they authored.
    // Permission checks must use the LOAM identity that actually authors on THIS calendar (its bound
    // identity), not scala's core getIdentity — events are signed via loam_core now (loam ADR 0004).
    // calAddr[calId] = that address; falls back to the default identity's address.
    property var calAddr: ({})
    function defaultAddr() { for (var i = 0; i < identities.length; i++) if (identities[i].id === defaultIdentityId) return identities[i].address; return "" }
    function addrFor(c) {
        if (c && c.binding) return root.calAddr[c.id] || ""   // Loam HD identity: its own address (empty until resolved)
        return (c && root.calAddr[c.id]) ? root.calAddr[c.id] : defaultAddr()
    }
    function isEditorMe(c) { if (!c) return true; var a = addrFor(c); if (c.owner === a) return true; var r = c.roles || {}; return r[a] === "editor" || r[a] === "admin" }
    function isViewerMe(c) { if (!c) return false; return (c.roles || {})[addrFor(c)] === "viewer" }
    function canAddTo(c) { if (isEditorMe(c)) return true; if (isViewerMe(c)) return false; return !c || c.open !== false }
    function canEditEvent(c, ev) { if (isEditorMe(c)) return true; if (isViewerMe(c)) return false; if (c && c.collab) return true; return !!ev && ev.creatorId === addrFor(c) }
    // Access tier (ADR 0019) — the three valid {open,collab} combos, presented as one choice so the
    // off-ladder "collaborative + closed" state can't be created. Closed→Open→Collaborative is a ladder.
    function calTierOf(c) { if (c && c.collab) return "collaborative"; if (!c || c.open !== false) return "open"; return "closed" }
    function calTierMeta(tier) {
        if (tier === "collaborative") return { open: true, collab: true }
        if (tier === "open") return { open: true, collab: false }
        return { open: false, collab: false } // closed
    }
    readonly property var accessTiers: [
        { tier: "closed",        title: Fq.t("Closed"),        desc: Fq.t("Only editors add events; everyone edits only their own.") },
        { tier: "open",          title: Fq.t("Open"),          desc: Fq.t("Anyone you invite can add events; everyone edits only their own.") },
        { tier: "collaborative", title: Fq.t("Collaborative"), desc: Fq.t("Anyone you invite can add — and edit or delete ANY event.") }
    ]
    // Event editor read-only: a NEW event needs add rights; an EXISTING event needs edit
    // rights on THAT event (yours, or you're an editor). Reactive to editCalId/editingEvent.
    readonly property bool eventReadOnly: editingEvent ? !canEditEvent(calById(editCalId), editingEvent) : !canAddTo(calById(editCalId))
    // Human "why can't I edit this" (ADR 0013). Desktop is single-identity, so the signing address
    // is myIdentity; when desktop gains per-calendar identities, resolve the bound one here.
    function readonlyReason(c, ev) {
        if (!c) return ""
        var a = root.addrFor(c)
        if (isViewerMe(c)) return "You're a viewer on \"" + c.name + "\" — read-only."
        if (ev && ev.creatorId && !isEditorMe(c) && ev.creatorId !== a)
            return "Only the author can edit this event (created by " + shortAuthor(ev.creatorId) + "). You're signing as " + shortAuthor(a) + "."
        if (c.owner && a !== c.owner && !isEditorMe(c))
            return "This calendar is owned by " + shortAuthor(c.owner) + ", but you're signing as " + shortAuthor(a) + ". Make a new calendar, or bind an identity that owns or can edit it."
        if (c.open === false && !isEditorMe(c))
            return "\"" + c.name + "\" is closed — only its owner/editors can add events. You're signing as " + shortAuthor(a) + "."
        return "You can't write to \"" + c.name + "\" as " + shortAuthor(a) + "."
    }
    // Inline validation — empty string == valid. Bound to the Save button + an error line.
    function eventError() {
        if (evTitle.text.trim() === "") return "Title is required."
        if (!/^\d{4}-\d{2}-\d{2}$/.test(evDate.text.trim())) return "Date must be YYYY-MM-DD."
        if (!root.evAllDay) {
            if (!/^\d{1,2}:\d{2}$/.test(evStart.text.trim())) return "Start time must be HH:MM."
            if (!/^\d{1,2}:\d{2}$/.test(evEnd.text.trim())) return "End time must be HH:MM."
        }
        return ""
    }
    property var evHistory: []             // getEventHistory result while editing
    property string evMyRsvp: ""           // ADR 0021: my optimistic attendance on the event being edited

    // ── richer-editor state (null-safe: absent on old events) ──
    property bool evAllDay: false
    property int evReminder: 10           // minutes before; 0 = none
    property string evRecurFreq: ""       // "" = does not repeat | daily/weekly/monthly/yearly
    readonly property var reminderOpts: [{ l: Fq.t("None"), v: 0 }, { l: Fq.t("10 min"), v: 10 }, { l: Fq.t("30 min"), v: 30 }, { l: Fq.t("1 hour"), v: 60 }, { l: Fq.t("1 day"), v: 1440 }]
    // ── attachments (ADR 0017 — stored in Logos Storage, sealed with the calendar key) ──
    property var evAttachments: []          // refs on the current event draft: {name,mime,size,storageCid,blobId}
    property bool attachBusy: false
    property string attachMsg: ""
    property string attachPollRef: ""       // ref currently being polled (upload blobId / download cid)
    property string attachPollMode: ""      // "upload" | "download"
    property string attachDiag: ""          // core's view of a pending transfer (shown under the message)
    property real attachProgress: -1        // 0..1 of a download in flight; -1 = unknown yet
    function humanSize(n) { n = n || 0; if (n < 1024) return n + " B"; if (n < 1048576) return (n / 1024).toFixed(1) + " KB"; return (n / 1048576).toFixed(1) + " MB" }
    function removeAttachment(i) { var a = root.evAttachments.slice(); a.splice(i, 1); root.evAttachments = a }
    function onAttachmentPicked(fileUrl) {
        var path = ("" + fileUrl).replace(/^file:\/\//, "")
        var name = path.split("/").pop()
        root.attachBusy = true; root.attachDiag = ""; root.attachMsg = "Sealing + uploading " + name + "…"
        // Basecamp returns string results JSON-quoted; unquote like coreVersion does, or the poll
        // asks about "\"<ref>\"" and never sees the transfer finish.
        root.coreAsync("uploadAttachment", [root.editCalId, path, name, ""], function (r) {
            var ref = root.unq(r)
            if (!ref) { root.attachBusy = false; root.attachMsg = "Upload failed to start"; return }
            root.attachPollRef = ref; root.attachPollMode = "upload"; attachPoll.restart()
        })
    }
    // Freequencies (#14): upload straight onto a night from the panel, through the same transfer.
    property string attachNightId: ""
    function uploadToNight(night, fileUrl) {
        if (!night || root.attachBusy) return
        var path = decodeURIComponent(("" + fileUrl).replace(/^file:\/\//, "")), name = path.split("/").pop()
        root.attachNightId = night.id
        root.attachBusy = true; root.attachDiag = ""; root.attachMsg = "Sealing + uploading " + name + "…"
        root.coreAsync("uploadAttachment", [night.calendarId, path, name, ""], function (r) {
            var ref = root.unq(r)
            if (!ref) { root.attachBusy = false; root.attachMsg = "Upload failed to start"; return }
            root.attachPollRef = ref; root.attachPollMode = "upload-night"; attachPoll.restart()
        })
    }
    // Freequencies (#15): posters stored as attachments are fetched once (when no transfer is running)
    // and then shown from the local copy.
    property var posterPaths: ({})          // cid -> local path
    property var posterQueue: []            // [{calId, cid, name}]
    property string posterCid: ""
    function posterSrc(night) {
        var s = Poster.sourceOf(night)
        if (!s) return ""
        if (s.src) return Privacy.imageAllowed(s.src, root.privacy, root.shownImages) ? s.src : ""
        if (root.posterPaths[s.cid]) return "file://" + root.posterPaths[s.cid]
        if (!root.posterQueue.some(function (q) { return q.cid === s.cid }) && root.posterCid !== s.cid)
            Qt.callLater(function () { root.posterQueue = root.posterQueue.concat([{ calId: night.calendarId, cid: s.cid, name: s.name }]) })
        return ""
    }
    Timer {
        interval: 1500; repeat: true; running: root.posterQueue.length > 0
        onTriggered: {
            if (root.attachBusy) return
            var q = root.posterQueue[0]; root.posterQueue = root.posterQueue.slice(1)
            if (root.posterPaths[q.cid]) return
            root.attachBusy = true; root.posterCid = q.cid
            root.coreAsync("downloadAttachment", [q.calId, q.cid, q.name], function (r) {
                var ref = root.unq(r)
                if (!ref) { root.attachBusy = false; root.posterCid = ""; return }
                root.attachPollRef = ref; root.attachPollMode = "poster"; attachPoll.restart()
            })
        }
    }
    function openAttachment(calId, cid, name) {
        if (!cid) { root.attachMsg = "Not uploaded yet"; return }
        root.attachBusy = true; root.attachDiag = ""; root.attachMsg = "Fetching " + (name || cid) + "…"
        root.coreAsync("downloadAttachment", [calId, cid, name || ""], function (r) {
            var ref = root.unq(r)
            if (!ref) { root.attachBusy = false; root.attachMsg = "Download failed to start"; return }
            root.attachPollRef = ref; root.attachPollMode = "download"; attachPoll.restart()
        })
    }
    property bool attachPollBusy: false
    function pollAttach() {
        if (root.attachPollBusy || !root.attachPollRef) return
        root.attachPollBusy = true
        var ref = root.attachPollRef
        root.coreAsync("attachmentStatus", [ref], function (raw) {
            root.attachPollBusy = false
            if (ref !== root.attachPollRef) return       // a newer transfer replaced this one
            root.applyAttachStatus(root.j(raw, {}))
        })
    }
    function applyAttachStatus(r) {
        if (r.pending) {                           // still working — keep polling
            if (r.note) root.attachDiag = r.note     // what the core sees (helps diagnose a hang)
            root.attachProgress = (r.total > 0) ? Math.min(0.99, (r.done || 0) / r.total) : -1
            return
        }
        root.attachDiag = ""; root.attachProgress = -1
        attachPoll.stop(); root.attachBusy = false
        if (root.attachPollMode === "poster") {           // Freequencies (#15): keep the poster, open nothing
            if (r.ok && r.path) { var m = {}; for (var k in root.posterPaths) m[k] = root.posterPaths[k]; m[root.posterCid] = r.path; root.posterPaths = m }
            root.posterCid = ""; return
        }
        if (!r.ok) { root.attachMsg = "Failed: " + (r.error || "unknown"); return }
        if (root.attachPollMode === "upload-night") {      // Freequencies (#14): add it to the night
            var night = root.eventById(root.attachNightId), ref = { name: r.name, mime: r.mime, size: r.size, storageCid: r.cid, blobId: r.blobId }
            root.attachMsg = ""
            if (night) root.editNight(night, function (up) { up.attachments = (Array.isArray(up.attachments) ? up.attachments : []).concat([ref]) }, "Attached " + r.name)
        } else if (root.attachPollMode === "upload-fund") {  // funding library: onto the anchor, then into the form
            var fref = { name: r.name, mime: r.mime, size: r.size, storageCid: r.cid, blobId: r.blobId }
            root.attachMsg = ""
            root.fundUploaded = root.fundUploaded.concat([{ cid: r.cid, name: r.name }])
            if (root.fundingAnchor) root.editNight(root.fundingAnchor, function (up) { up.attachments = (Array.isArray(up.attachments) ? up.attachments : []).concat([fref]) }, "Uploaded " + r.name)
        } else if (root.attachPollMode === "upload") {
            var a = root.evAttachments.slice()
            a.push({ name: r.name, mime: r.mime, size: r.size, storageCid: r.cid, blobId: r.blobId })
            root.evAttachments = a; root.attachMsg = "Attached " + r.name
        } else {
            root.attachMsg = "Saved to " + r.path
            Qt.openUrlExternally("file://" + r.path)
        }
    }
    readonly property var recurOpts: [{ l: Fq.t("Does not repeat"), v: "" }, { l: Fq.t("Daily"), v: "daily" }, { l: Fq.t("Weekly"), v: "weekly" }, { l: Fq.t("Monthly"), v: "monthly" }, { l: Fq.t("Yearly"), v: "yearly" }]
    // Build the recur object from the current editor controls (null when "Does not repeat").
    function buildRecur() {
        if (!root.evRecurFreq) return null
        var n = Math.max(1, Math.floor(parseInt(evRecurInterval.text) || 1))
        var o = { freq: root.evRecurFreq, interval: n }
        var u = evRecurUntil.text.trim()
        if (u !== "") { var t = Date.parse(u); if (!isNaN(t)) o.until = t }
        return o
    }
    // True when the event being edited is (part of) a recurring series.
    function editingRecurring() {
        return root.editingEvent && root.editingEvent.recur && root.editingEvent.recur.freq
    }

    // Populate evFieldsModel (declared in the event popup) from the calendar's schema,
    // seeding each row from the event's stored `fields`. Clearing+refilling recreates
    // the Repeater delegates, so every open gets fresh reactive bindings.
    function seedFieldVals(calId, ev) {
        evFieldsModel.clear()
        var sch = schemaFor(calId)
        var src = (ev && ev.fields) ? ev.fields : {}
        for (var i = 0; i < sch.length; i++) {
            var f = sch[i], k = f.key
            var has = (src[k] !== undefined && src[k] !== null)
            evFieldsModel.append({
                key: k,
                label: f.label || k,
                ftype: f.type || "text",
                opts: JSON.stringify(f.options || []),
                sval: (has && f.type !== "bool") ? String(src[k]) : "",
                bval: (f.type === "bool") ? (has ? !!src[k] : false) : false
            })
        }
    }
    // Collect custom-field values into a typed object (only meaningful when schema non-empty).
    function collectFieldVals(calId) {
        var sch = schemaFor(calId)
        var byKey = {}
        for (var j = 0; j < evFieldsModel.count; j++) {
            var it = evFieldsModel.get(j)
            byKey[it.key] = { sval: it.sval, bval: it.bval }
        }
        var out = {}
        for (var i = 0; i < sch.length; i++) {
            var f = sch[i], row = byKey[f.key] || { sval: "", bval: false }
            if (f.type === "number") out[f.key] = (row.sval === "") ? 0 : parseFloat(row.sval)
            else if (f.type === "bool") out[f.key] = !!row.bval
            else out[f.key] = String(row.sval || "")
        }
        return out
    }
    function openNewEvent() {
        var w = writableCalendars()
        if (w.length === 0) { newCalPopup.open(); return }
        editingEvent = null; editingOcc = null
        root.evCals = w
        // Preselect the calendar you last added an event to (if still writable), else the first.
        var pre = w[0].id
        if (root.lastCalId !== "") { for (var k = 0; k < w.length; k++) if (w[k].id === root.lastCalId) { pre = root.lastCalId; break } }
        editCalId = pre
        evHistory = []
        var start = new Date(selectedDay); start.setHours(9, 0, 0, 0)
        var end = new Date(selectedDay); end.setHours(10, 0, 0, 0)
        evTitle.text = ""; evDate.text = fmtDateInput(start)
        evStart.text = fmtTimeInput(start); evEnd.text = fmtTimeInput(end); evNotes.text = ""
        evAllDay = false; evReminder = 10; evRecurFreq = ""
        evLocation.text = ""; evUrl.text = ""; evRecurInterval.text = "1"; evRecurUntil.text = ""
        seedFieldVals(editCalId, null)
        root.evAttachments = []; root.attachBusy = false; root.attachMsg = ""
        eventPopup.open()
    }
    // `occ` may be an expanded occurrence — series edits operate on the MASTER, so
    // load the real event (with its recurrence rule + true start date) by seriesId.
    function openEditEvent(occ) {
        var ev = occ
        root.evCals = writableCalendars()
        if (occ && occ.seriesId) { var m = root.eventById(occ.seriesId); if (m) ev = m }
        editingEvent = ev
        editingOcc = (occ && occ.seriesId !== undefined) ? occ : null
        editCalId = ev.calendarId
        var s = new Date(ev.startTime), e = new Date(ev.endTime)
        evTitle.text = ev.title || ""; evDate.text = fmtDateInput(s)
        evStart.text = fmtTimeInput(s); evEnd.text = fmtTimeInput(e); evNotes.text = ev.description || ""
        evAllDay = !!ev.allDay
        evReminder = (ev.reminderMin !== undefined && ev.reminderMin !== null) ? ev.reminderMin : 10
        evLocation.text = ev.location || ""
        evUrl.text = ev.url || ""
        var r = ev.recur
        evRecurFreq = (r && r.freq) ? r.freq : ""
        evRecurInterval.text = (r && r.interval) ? String(r.interval) : "1"
        evRecurUntil.text = (r && typeof r.until === "number") ? fmtDateInput(new Date(r.until)) : ""
        seedFieldVals(ev.calendarId, ev)
        root.evAttachments = (ev.attachments && ev.attachments.length) ? ev.attachments.slice() : []
        root.attachBusy = false; root.attachMsg = ""
        root.evMyRsvp = (ev.rsvps && ev.rsvps[root.addrFor(root.calById(ev.calendarId))]) || ""
        root.evHistory = []
        var histId = ev.id
        root.coreAsync("getEventHistory", [ev.calendarId, ev.id], function (r) {
            if (root.editingEvent && root.editingEvent.id === histId) root.evHistory = root.j(r, [])
        })
        eventPopup.open()
    }
    // ADR 0021: set my attendance (self-scoped); optimistic + refresh. "" retracts.
    function setRsvp(status) {
        if (!root.editingEvent) return
        var next = (root.evMyRsvp === status) ? "" : status
        root.evMyRsvp = next
        root.coreAsync("setRsvp", [root.editCalId, root.editingEvent.id, next], function () { root.refresh() })
    }
    // ── comments (ADR 0024): Scala `ext` items, ns "scala", kind "comment", data { text } ──
    // Read from the LIVE folded event (root.events updates on poll), so a peer's comment shows up.
    function commentsOf(ev) {
        var live = ev ? (root.eventById(ev.id) || ev) : null
        var out = [], xs = (live && live.ext) || []
        for (var i = 0; i < xs.length; i++) if (xs[i].ns === "scala" && xs[i].kind === "comment") out.push(xs[i])
        return out
    }
    property bool commentBusy: false
    function postComment(text) {
        text = String(text || "").trim()
        if (!text || root.commentBusy || !root.editingEvent) return
        root.commentBusy = true
        var item = { ns: "scala", kind: "comment", target: root.editingEvent.id, data: { text: text } }
        root.coreAsync("postExt", [root.editCalId, JSON.stringify(item)], function (r) {
            root.commentBusy = false
            var res = root.j(r, {})
            if (res && res.ok) { commentInput.text = ""; root.refresh() }
            else root.notify(Fq.t("Couldn't post the comment") + (res && res.error ? ": " + res.error : "."), true)
        })
    }
    function deleteComment(id) {
        root.coreAsync("deleteExt", [root.editCalId, id], function (r) {
            var res = root.j(r, {})
            if (res && res.ok) root.refresh()
            else root.notify(Fq.t("Couldn't delete the comment") + (res && res.error ? ": " + res.error : "."), true)
        })
    }
    // Merge my optimistic RSVP over the folded map, count a status.
    function rsvpCount(status) {
        // Read the LIVE folded event (root.events updates on poll), not the open-time snapshot, so a
        // peer's RSVP that arrives while the editor is open is counted.
        var ev = root.editingEvent ? (root.eventById(root.editingEvent.id) || root.editingEvent) : null
        var m = {}; var r = ev ? ev.rsvps : null
        if (r) for (var k in r) m[k] = r[k]
        var me = root.addrFor(root.calById(root.editCalId))
        if (me) { if (root.evMyRsvp) m[me] = root.evMyRsvp; else delete m[me] }
        var n = 0; for (var a in m) if (m[a] === status) n++
        return n
    }
    function saveEvent() {
        var s = parseDateTime(evDate.text, evStart.text)
        var e = parseDateTime(evDate.text, evEnd.text)
        if (root.evAllDay) {
            // all-day → clamp to the day's bounds so downstream code still has valid times
            s = new Date(s.getFullYear(), s.getMonth(), s.getDate(), 0, 0, 0, 0)
            e = new Date(s.getFullYear(), s.getMonth(), s.getDate(), 23, 59, 0, 0)
        } else if (e.getTime() <= s.getTime()) {
            e = new Date(s.getTime() + 3600000)
        }
        var hasSchema = schemaFor(editCalId).length > 0
        var recur = root.buildRecur()
        if (editingEvent) {
            var up = editingEvent
            delete up.seriesId; delete up.occ    // never persist expanded-occurrence markers
            up.title = evTitle.text.trim(); up.startTime = s.getTime(); up.endTime = e.getTime(); up.description = evNotes.text.trim()
            up.allDay = root.evAllDay
            up.location = evLocation.text.trim()
            up.url = evUrl.text.trim()
            up.reminderMin = root.evReminder
            up.recur = recur    // null clears a previous recurrence
            if (hasSchema) up.fields = collectFieldVals(editCalId)
            up.attachments = root.evAttachments
            root.coreAsync("updateEvent", [JSON.stringify(up)], function () { root.refresh() })
        } else {
            var nv = {
                title: evTitle.text.trim(), startTime: s.getTime(), endTime: e.getTime(),
                allDay: root.evAllDay, description: evNotes.text.trim(),
                location: evLocation.text.trim(), url: evUrl.text.trim(), reminderMin: root.evReminder
            }
            if (recur) nv.recur = recur
            if (hasSchema) nv.fields = collectFieldVals(editCalId)
            if (root.evAttachments.length) nv.attachments = root.evAttachments
            root.coreAsync("createEvent", [editCalId, JSON.stringify(nv)], function () { root.refresh() })
            root.lastCalId = editCalId       // preselect this calendar next time

        }
        eventPopup.close(); refresh()
    }
    // Duplicate an existing event in one click → a new event with the same fields (same time; the
    // user moves/edits it after). Freequencies: fast setup of similar nights. Needs add rights.
    function duplicateEvent() {
        if (!root.editingEvent) return
        var src = root.editingEvent
        var nv = {
            title: (src.title || Fq.t("(untitled)")) + Fq.t(" (copy)"),
            startTime: src.startTime, endTime: src.endTime, allDay: !!src.allDay,
            description: src.description || "", location: src.location || "", url: src.url || "",
            reminderMin: src.reminderMin || 0
        }
        if (src.recur) nv.recur = src.recur
        if (src.fields) nv.fields = src.fields
        if (src.attachments && src.attachments.length) nv.attachments = src.attachments
        root.coreAsync("createEvent", [root.editCalId, JSON.stringify(nv)], function () { root.refresh() })
        root.lastCalId = root.editCalId
        eventPopup.close(); refresh()
        root.notify(Fq.t("Event duplicated"))
    }
    // Drag & drop: move an event's occurrence to another day, preserving its time-of-day + duration.
    // Edits the underlying event (LWW upsert). Refuses (with a toast) if you can't edit it.
    function moveEventToDay(ev, day) {
        if (!ev || !day) return
        var s = new Date(ev.startTime)
        if (root.sameDay(s, day)) return   // dropped on its own day — no-op
        var c = root.calById(ev.calendarId)
        if (!root.canEditEvent(c, ev)) { root.notify(Fq.t("You can't move this event."), true); return }
        var dur = ev.endTime - ev.startTime
        var ns = new Date(day.getFullYear(), day.getMonth(), day.getDate(), s.getHours(), s.getMinutes(), 0, 0)
        var up = JSON.parse(JSON.stringify(ev))
        delete up.seriesId; delete up.occ
        up.startTime = ns.getTime(); up.endTime = ns.getTime() + dur
        root.coreAsync("updateEvent", [JSON.stringify(up)], function () { root.refresh() })
        root.notify((ev.recur ? Fq.t("Moved series to ") : Fq.t("Moved to ")) + Fq.fmtDate(ns, "MMM d"))
    }
    function deleteEvent() { if (editingEvent) deleteEventPopup.open() }   // confirm first (destructive)
    function doDeleteEvent() {
        var ev = editingEvent
        if (ev) {
            if (root.selectedNight && (root.selectedNight.seriesId || root.selectedNight.id) === ev.id) root.selectedNight = null
            root.coreAsync("deleteEvent", [ev.id], function (r) {
                var res = root.j(r, null)
                if (res && res.ok === false) root.notify(Fq.t("Couldn't delete it") + (res.error ? ": " + res.error : ""), true)
                else root.notify(Fq.t("Deleted “%1”", [ev.title || Fq.t("(untitled)")]))
                root.refresh()
            })
        }
        deleteEventPopup.close(); eventPopup.close(); refresh()
    }

    // Native file picker for attachments; poll timer for the async upload/download (no blocking IPC).
    FileDialog {
        id: attachFileDialog
        title: Fq.t("Choose a file to attach")
        onAccepted: root.onAttachmentPicked(attachFileDialog.selectedFile)
    }
    Timer { id: attachPoll; interval: 600; repeat: true; onTriggered: root.pollAttach() }

    // ── toast: surface outcomes/failures instead of the old silent "" swallow ──
    property string toastMsg: ""
    property bool toastErr: false
    // Messages pass through the translation table whole (library errors come in English).
    function notify(msg, isErr) { root.toastMsg = Fq.t(String(msg)); root.toastErr = !!isErr; toastTimer.restart() }
    Timer { id: toastTimer; interval: 4500; onTriggered: root.toastMsg = "" }
    Rectangle {
        visible: root.toastMsg !== ""
        z: 99999
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom; anchors.bottomMargin: 24
        width: Math.min(parent.width - 32, toastLbl.implicitWidth + 34)
        height: toastLbl.implicitHeight + 20; radius: 0
        color: root.toastErr ? root.cRed : root.cSurface
        border.width: 1; border.color: root.toastErr ? root.cRed : root.cSurface2
        FText {
            id: toastLbl; anchors.centerIn: parent; width: Math.min(root.width - 60, implicitWidth)
            text: root.toastMsg; color: root.toastErr ? "#ffffff" : root.cText
            font.pixelSize: 13; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter
        }
        MouseArea { anchors.fill: parent; onClicked: root.toastMsg = "" }
    }

    // Drag proxy — a floating card following the cursor while dragging an agenda event onto a day.
    Rectangle {
        id: dragProxy; z: 100000; visible: false
        width: 170; height: 40; radius: 0; opacity: 0.92
        color: root.cSurface; border.width: 1; border.color: root.cBlue
        property var dragEv: null
        Drag.active: dragProxy.visible
        Drag.hotSpot.x: width / 2; Drag.hotSpot.y: height / 2
        RowLayout {
            anchors.fill: parent; anchors.margins: 6; spacing: 5
            Rectangle { width: 3; height: 24; radius: 0; color: dragProxy.dragEv ? root.evColor(dragProxy.dragEv) : "transparent"; Layout.alignment: Qt.AlignVCenter }
            FText { text: dragProxy.dragEv ? (dragProxy.dragEv.title || Fq.t("(untitled)")) : ""; color: root.cText; font.pixelSize: 12; elide: Text.ElideRight; Layout.fillWidth: true; Layout.alignment: Qt.AlignVCenter }
        }
    }

    // ── iCalendar (.ics) import/export (operates on root.setCalId) ─────────────
    function onIcsExportPicked(fileUrl) {
        var path = ("" + fileUrl).replace(/^file:\/\//, "")
        root.coreAsync("exportCalendarIcsFile", [root.setCalId, path], function (raw) {
            var r = root.j(raw, null)
            if (r && r.ok) root.notify(Fq.t("Exported ") + (r.events || 0) + Fq.t(" event(s) → ") + r.path, false)
            else root.notify(Fq.t("Export failed: ") + ((r && r.error) || "unknown"), true)
        })
    }
    function onIcsImportPicked(fileUrl) {
        var path = ("" + fileUrl).replace(/^file:\/\//, "")
        root.coreAsync("importIcsFile", [root.setCalId, path], function (raw) {
            var r = root.j(raw, null)
            if (r && !r.error && typeof r.imported === "number") {
                root.notify(Fq.t("Imported ") + r.imported + Fq.t(" event(s)") + (r.skipped ? (Fq.t(", skipped ") + r.skipped) : ""), false)
                root.refresh()
            } else root.notify(Fq.t("Import failed: ") + ((r && r.error) || "unknown"), true)
        })
    }
    FileDialog {
        id: icsSaveDialog
        title: Fq.t("Export calendar to .ics")
        fileMode: FileDialog.SaveFile
        nameFilters: ["iCalendar (*.ics)", "All files (*)"]
        onAccepted: root.onIcsExportPicked(icsSaveDialog.selectedFile)
    }
    FileDialog {
        id: icsOpenDialog
        title: Fq.t("Import events from .ics")
        nameFilters: ["iCalendar (*.ics)", "All files (*)"]
        onAccepted: root.onIcsImportPicked(icsOpenDialog.selectedFile)
    }

    Popup {
        id: eventPopup
        anchors.centerIn: Overlay.overlay
        width: 500; modal: true; padding: Theme.spacing.large
        background: Rectangle { radius: 0; color: root.cSurface; border.width: 1; border.color: root.cSurface2 }
        // Scrolls when the editor is taller than the window (comments, clash list, custom fields).
        height: Math.min(evCol.implicitHeight + topPadding + bottomPadding, (Overlay.overlay ? Overlay.overlay.height : 800) - 40)
        Flickable {
            id: evFlick
            anchors.fill: parent; clip: true
            contentWidth: width; contentHeight: evCol.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {}
        ColumnLayout {
            id: evCol
            width: evFlick.width; spacing: Theme.spacing.small
            DText { text: (root.editingEvent ? Fq.t("Edit event") : Fq.t("New event")).toUpperCase(); color: root.cText; size: 30 }

            FText { text: Fq.t("Calendar"); color: root.cFaint; font.pixelSize: 12 }
            ComboBox {
                id: evCalSelect
                Layout.fillWidth: true
                enabled: !root.editingEvent        // can't move an event to another calendar
                opacity: enabled ? 1 : 0.6
                model: root.evCals
                textRole: "name"
                currentIndex: {
                    var m = root.evCals
                    for (var i = 0; i < m.length; i++) if (m[i].id === root.editCalId) return i
                    return -1
                }
                onActivated: function (index) {
                    var m = root.evCals
                    if (index >= 0 && index < m.length) {
                        root.editCalId = m[index].id
                        // Re-seed custom fields for the newly-picked calendar — its schema
                        // differs, so the inputs must rebuild (else fields never show unless
                        // the target calendar happened to be the one seeded on open).
                        seedFieldVals(root.editCalId, editingEvent)
                    }
                }
                contentItem: FText {
                    leftPadding: 10; rightPadding: 28
                    text: evCalSelect.displayText || Fq.t("(calendar)")
                    color: root.cText; font.pixelSize: 14
                    verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight
                }
                background: Rectangle {
                    implicitHeight: 34; radius: 0; color: root.cBase
                    border.width: 1; border.color: root.cSurface2
                }
                delegate: ItemDelegate {
                    width: evCalSelect.width
                    highlighted: evCalSelect.highlightedIndex === index
                    contentItem: RowLayout {
                        spacing: 6
                        Rectangle { width: 10; height: 10; radius: 0; color: root.calColor(modelData.id); Layout.alignment: Qt.AlignVCenter }
                        FText { text: modelData.name || Fq.t("(cal)"); color: root.cText; font.pixelSize: 14; elide: Text.ElideRight; Layout.fillWidth: true }
                    }
                    background: Rectangle { color: highlighted ? root.cSurface : root.cSurface }
                }
                popup: Popup {
                    y: evCalSelect.height
                    width: evCalSelect.width
                    implicitHeight: Math.min(contentItem.implicitHeight + 2, 260)
                    padding: 1
                    background: Rectangle { radius: 0; color: root.cSurface; border.width: 1; border.color: root.cSurface2 }
                    contentItem: ListView {
                        clip: true
                        implicitHeight: contentHeight
                        model: evCalSelect.popup.visible ? evCalSelect.delegateModel : null
                        currentIndex: evCalSelect.highlightedIndex
                        ScrollIndicator.vertical: ScrollIndicator {}
                    }
                }
            }

            FText { text: Fq.t("Title"); color: root.cFaint; font.pixelSize: 12 }
            Field { id: evTitle; readOnly: root.eventReadOnly; Layout.fillWidth: true; placeholderText: Fq.t("Event title") }

            // all-day toggle — hides the time inputs when on
            Row {
                spacing: 8
                Rectangle {
                    width: 22; height: 22; radius: 0
                    color: root.evAllDay ? root.cBlue : root.cBase
                    border.width: 1; border.color: root.cSurface2
                    FText { anchors.centerIn: parent; visible: root.evAllDay; text: "✓"; color: root.cBase; font.pixelSize: 14 }
                    MouseArea { anchors.fill: parent; onClicked: root.evAllDay = !root.evAllDay }
                }
                FText { text: Fq.t("All-day"); color: root.cText; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter }
            }

            RowLayout {
                Layout.fillWidth: true; spacing: Theme.spacing.small
                ColumnLayout { Layout.fillWidth: true; FText { text: Fq.t("Date"); color: root.cFaint; font.pixelSize: 12 }
                    Field { id: evDate; readOnly: true; Layout.fillWidth: true; placeholderText: Fq.t("YYYY-MM-DD")
                        MouseArea { anchors.fill: parent; enabled: !root.eventReadOnly; cursorShape: Qt.PointingHandCursor; onClicked: datePicker.openFor(evDate, evDate.text) } } }
                ColumnLayout { visible: !root.evAllDay; FText { text: Fq.t("Start"); color: root.cFaint; font.pixelSize: 12 }
                    Field { id: evStart; readOnly: true; Layout.preferredWidth: 80; placeholderText: "HH:MM"
                        MouseArea { anchors.fill: parent; enabled: !root.eventReadOnly; cursorShape: Qt.PointingHandCursor; onClicked: timePicker.openFor(evStart, evStart.text) } } }
                ColumnLayout { visible: !root.evAllDay; FText { text: Fq.t("End"); color: root.cFaint; font.pixelSize: 12 }
                    Field { id: evEnd; readOnly: true; Layout.preferredWidth: 80; placeholderText: "HH:MM"
                        MouseArea { anchors.fill: parent; enabled: !root.eventReadOnly; cursorShape: Qt.PointingHandCursor; onClicked: timePicker.openFor(evEnd, evEnd.text) } } }
            }

            FText { text: Fq.t("Notes"); color: root.cFaint; font.pixelSize: 12 }
            Field { id: evNotes; readOnly: root.eventReadOnly; Layout.fillWidth: true; placeholderText: Fq.t("Optional") }

            FText { text: Fq.t("Location"); color: root.cFaint; font.pixelSize: 12 }
            Field { id: evLocation; readOnly: root.eventReadOnly; Layout.fillWidth: true; placeholderText: Fq.t("Where") }

            FText { text: Fq.t("Meeting link"); color: root.cFaint; font.pixelSize: 12 }
            Field {
                id: evUrl; readOnly: root.eventReadOnly; Layout.fillWidth: true; placeholderText: "https://…"
                inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhUrlCharactersOnly
            }

            // ── attachments (Logos Storage, sealed with the calendar key) ──
            FText { text: Fq.t("Attachments"); color: root.cFaint; font.pixelSize: 12 }
            Repeater {
                model: root.evAttachments
                delegate: RowLayout {
                    Layout.fillWidth: true; spacing: 6
                    FText {
                        Layout.fillWidth: true
                        text: "📎 " + (modelData.name || "file") + (modelData.size ? "  (" + root.humanSize(modelData.size) + ")" : "")
                        color: root.cBlue; font.pixelSize: 13; elide: Text.ElideMiddle
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: root.openAttachment(root.editCalId, modelData.storageCid, modelData.name) }
                    }
                    FText {
                        visible: !root.eventReadOnly; text: "✕"; color: root.cYellow; font.pixelSize: 14
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.removeAttachment(index) }
                    }
                }
            }
            FText { visible: root.attachMsg !== ""; text: root.attachMsg; color: root.cSub; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true }
            Rectangle {
                visible: root.attachBusy && root.attachPollMode === "download"
                Layout.fillWidth: true; height: 4; radius: 0; color: root.cSurface2
                Rectangle { height: parent.height; radius: 0; color: root.cBlue
                    width: parent.width * Math.max(0.02, root.attachProgress >= 0 ? root.attachProgress : 0) }
            }
            FText { visible: root.attachBusy && root.attachPollMode === "download"; text: root.attachProgress >= 0 ? Math.round(root.attachProgress * 100) + "%" : Fq.t("Finding a source…"); color: root.cSub; font.pixelSize: 12 }
            FText { visible: root.attachBusy && root.attachDiag !== ""; text: root.attachDiag; color: root.cFaint; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true }
            FqButton {
                visible: !root.eventReadOnly
                text: root.attachBusy ? Fq.t("Working…") : Fq.t("＋ Attach file")
                enabled: !root.attachBusy
                onClicked: attachFileDialog.open()
            }

            // reminder chips
            FText { text: Fq.t("Reminder"); color: root.cFaint; font.pixelSize: 12 }
            Flow {
                Layout.fillWidth: true; spacing: 6
                Repeater {
                    model: root.reminderOpts
                    delegate: Rectangle {
                        height: 28; radius: 0; width: remLbl.width + 20
                        color: root.evReminder === modelData.v ? root.cSurface : root.cBase
                        border.width: 1
                        border.color: root.evReminder === modelData.v ? root.cBlue : root.cSurface2
                        FText { id: remLbl; anchors.centerIn: parent; text: Fq.t(modelData.l); color: root.cText; font.pixelSize: 13 }
                        MouseArea { anchors.fill: parent; onClicked: root.evReminder = modelData.v }
                    }
                }
            }

            // recurrence
            FText { text: Fq.t("Repeat"); color: root.cFaint; font.pixelSize: 12 }
            Flow {
                Layout.fillWidth: true; spacing: 6
                Repeater {
                    model: root.recurOpts
                    delegate: Rectangle {
                        height: 28; radius: 0; width: recLbl.width + 20
                        color: root.evRecurFreq === modelData.v ? root.cSurface : root.cBase
                        border.width: 1
                        border.color: root.evRecurFreq === modelData.v ? root.cBlue : root.cSurface2
                        FText { id: recLbl; anchors.centerIn: parent; text: Fq.t(modelData.l); color: root.cText; font.pixelSize: 13 }
                        MouseArea { anchors.fill: parent; onClicked: root.evRecurFreq = modelData.v }
                    }
                }
            }
            RowLayout {
                visible: root.evRecurFreq !== ""
                Layout.fillWidth: true; spacing: Theme.spacing.small
                ColumnLayout { FText { text: Fq.t("Every N"); color: root.cFaint; font.pixelSize: 12 } Field { id: evRecurInterval; Layout.preferredWidth: 70; text: "1"; inputMethodHints: Qt.ImhFormattedNumbersOnly; placeholderText: "1" } }
                ColumnLayout { Layout.fillWidth: true; FText { text: Fq.t("Until (optional)"); color: root.cFaint; font.pixelSize: 12 } Field { id: evRecurUntil; Layout.fillWidth: true; placeholderText: Fq.t("YYYY-MM-DD") } }
            }
            FText {
                visible: root.evRecurFreq !== ""
                text: root.recurLabel(root.buildRecur())
                color: root.cSub; font.pixelSize: 12
            }

            // note when editing a recurring series
            FText {
                visible: !!root.editingRecurring()
                text: Fq.t("Part of a repeating event — changes apply to the whole series.")
                color: root.cFaint; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true
            }

            // ── custom fields (schema-driven) — nothing rendered for a plain calendar ──
            ListModel { id: evFieldsModel }
            Repeater {
                model: evFieldsModel
                delegate: ColumnLayout {
                    id: fieldRow
                    Layout.fillWidth: true; Layout.topMargin: 2; spacing: 3
                    property int rowIndex: index
                    property string curVal: model.sval        // reactive: updates on setProperty
                    property bool curBool: model.bval
                    property string optsJson: model.opts
                    FText {
                        text: (model.label || model.key) + (model.ftype === "number" ? Fq.t(" (number)") : (model.ftype === "url" ? Fq.t(" (url)") : ""))
                        color: root.cFaint; font.pixelSize: 12
                    }
                    // bool → checkbox toggle
                    Row {
                        visible: model.ftype === "bool"
                        spacing: 8
                        Rectangle {
                            width: 22; height: 22; radius: 0
                            color: fieldRow.curBool ? root.cBlue : root.cBase
                            border.width: 1; border.color: root.cSurface2
                            FText { anchors.centerIn: parent; visible: fieldRow.curBool; text: "✓"; color: root.cBase; font.pixelSize: 14 }
                            MouseArea { anchors.fill: parent; onClicked: evFieldsModel.setProperty(fieldRow.rowIndex, "bval", !fieldRow.curBool) }
                        }
                        FText { text: fieldRow.curBool ? Fq.t("Yes") : Fq.t("No"); color: root.cText; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter }
                    }
                    // enum → selectable chips from options
                    Flow {
                        visible: model.ftype === "enum"
                        Layout.fillWidth: true; spacing: 6
                        Repeater {
                            model: JSON.parse(fieldRow.optsJson || "[]")
                            delegate: Rectangle {
                                height: 28; radius: 0; width: chipLbl.width + 20
                                color: fieldRow.curVal === modelData ? root.cSurface : root.cBase
                                border.width: 1
                                border.color: fieldRow.curVal === modelData ? root.cBlue : root.cSurface2
                                FText { id: chipLbl; anchors.centerIn: parent; text: modelData; color: root.cText; font.pixelSize: 13 }
                                MouseArea { anchors.fill: parent; onClicked: evFieldsModel.setProperty(fieldRow.rowIndex, "sval", modelData) }
                            }
                        }
                    }
                    // everything else → a Field (numeric for number, no autocapitalize for url)
                    Field {
                        visible: model.ftype !== "bool" && model.ftype !== "enum"
                        Layout.fillWidth: true
                        text: model.sval
                        inputMethodHints: model.ftype === "number" ? Qt.ImhFormattedNumbersOnly
                                          : (model.ftype === "url" ? (Qt.ImhNoAutoUppercase | Qt.ImhUrlCharactersOnly) : Qt.ImhNone)
                        placeholderText: model.ftype === "date" ? Fq.t("YYYY-MM-DD")
                                         : (model.ftype === "datetime" ? "YYYY-MM-DD HH:MM"
                                         : (model.ftype === "color" ? "#rrggbb"
                                         : (model.ftype === "url" ? "https://…" : "")))
                        onTextChanged: evFieldsModel.setProperty(fieldRow.rowIndex, "sval", text)
                    }
                }
            }

            // ── clash warning: other events in this calendar overlap this occurrence (a hint, not a block) ──
            Rectangle {
                readonly property var clashList: root.editingEvent !== null ? root.clashesOf(root.editingOcc) : []
                visible: clashList.length > 0
                Layout.fillWidth: true; Layout.topMargin: Theme.spacing.small
                implicitHeight: clashCol.implicitHeight + 16
                color: "transparent"; radius: 0; border.width: 1; border.color: root.cRed
                Column {
                    id: clashCol
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
                    spacing: 2
                    FText {
                        textFormat: Text.PlainText; color: root.cRed; font.pixelSize: 12; font.weight: Theme.typography.weightMedium
                        text: Fq.t("⚠ Overlaps ") + (parent.parent.clashList.length === 1 ? Fq.t("another event") : parent.parent.clashList.length + Fq.t(" other events")) + Fq.t(" in this calendar")
                    }
                    Repeater {
                        model: parent.parent.clashList.slice(0, 5)
                        delegate: FText {
                            textFormat: Text.PlainText; color: root.cText; font.pixelSize: 12; elide: Text.ElideRight; width: clashCol.width
                            text: (modelData.title || Fq.t("(untitled)")) + " · " + new Date(modelData.startTime).toLocaleDateString() + " " + root.fmtTime(modelData.startTime) + "–" + root.fmtTime(modelData.endTime)
                        }
                    }
                }
            }

            // ── comments (ADR 0024): any member may comment; authors and owners/editors may delete ──
            ColumnLayout {
                id: commentsBox
                readonly property var list: root.editingEvent !== null ? root.commentsOf(root.editingEvent) : []
                visible: root.editingEvent !== null
                Layout.fillWidth: true; Layout.topMargin: Theme.spacing.small; spacing: 6
                FText { text: Fq.t("Comments") + (commentsBox.list.length ? " (" + commentsBox.list.length + ")" : ""); color: root.cFaint; font.pixelSize: 12 }
                Repeater {
                    model: commentsBox.list
                    delegate: ColumnLayout {
                        required property var modelData
                        readonly property bool mine: modelData.author === root.addrFor(root.calById(root.editCalId))
                        Layout.fillWidth: true; spacing: 2
                        RowLayout {
                            Layout.fillWidth: true; spacing: 8
                            FText { Layout.fillWidth: true; elide: Text.ElideRight; color: root.cSub; font.pixelSize: 12
                                text: (parent.parent.mine ? Fq.t("You") : String(parent.parent.modelData.author).substring(0, 8) + "…") + " · " + Fq.fmtDateTime(new Date(parent.parent.modelData.hlc.wall), "d MMM hh:mm") }
                            FText { visible: parent.parent.mine || root.isEditorMe(root.calById(root.editCalId)); text: Fq.t("Delete"); color: root.cRed; font.pixelSize: 12
                                MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: root.deleteComment(parent.parent.parent.modelData.id) } }
                        }
                        FText { Layout.fillWidth: true; wrapMode: Text.Wrap; color: root.cText; font.pixelSize: 13
                            text: (parent.modelData.data && typeof parent.modelData.data.text === "string") ? parent.modelData.data.text : Fq.t("(empty)") }
                    }
                }
                FText { visible: !root.coreHasComments; Layout.fillWidth: true; wrapMode: Text.Wrap; color: root.cSub; font.pixelSize: 12
                    text: Fq.t("Update the ‘scala’ package to 0.12.0+ in Basecamp to post comments.") }
                RowLayout {
                    visible: root.coreHasComments
                    Layout.fillWidth: true; spacing: 8
                    TextField {
                        id: commentInput
                        Layout.fillWidth: true; placeholderText: Fq.t("Add a comment…"); color: root.cText; font.pixelSize: 13
                        onAccepted: root.postComment(text)
                    }
                    Rectangle {
                        width: postLbl.implicitWidth + 24; height: 32; radius: 0
                        opacity: commentInput.text.trim() === "" || root.commentBusy ? 0.4 : 1
                        color: root.cSurface; border.width: 1; border.color: root.cSurface2
                        FText { id: postLbl; textFormat: Text.PlainText; anchors.centerIn: parent; text: root.commentBusy ? Fq.t("Posting…") : Fq.t("Post"); color: root.cText; font.pixelSize: 13 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.postComment(commentInput.text) }
                    }
                }
            }

            // ── RSVP (ADR 0021) — your own attendance; any member can set it ──
            ColumnLayout {
                visible: root.editingEvent !== null
                Layout.fillWidth: true; Layout.topMargin: Theme.spacing.small; spacing: 4
                FText { text: Fq.t("Your RSVP"); color: root.cFaint; font.pixelSize: 12 }
                Flow {
                    Layout.fillWidth: true; spacing: 6
                    Repeater {
                        model: [{ k: "going", l: Fq.t("Going") }, { k: "maybe", l: Fq.t("Maybe") }, { k: "no", l: Fq.t("No") }]
                        delegate: Rectangle {
                            height: 28; radius: 0; width: rsvpLbl.width + 20
                            color: root.evMyRsvp === modelData.k ? root.cSurface : root.cBase
                            border.width: 1
                            border.color: root.evMyRsvp === modelData.k ? root.cBlue : root.cSurface2
                            FText { id: rsvpLbl; anchors.centerIn: parent; text: Fq.t(modelData.l); color: root.cText; font.pixelSize: 13 }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.setRsvp(modelData.k) }
                        }
                    }
                }
                FText {
                    text: root.rsvpCount("going") + Fq.t(" going · ") + root.rsvpCount("maybe") + Fq.t(" maybe · ") + root.rsvpCount("no") + Fq.t(" no")
                    color: root.cSub; font.pixelSize: 12
                }
            }

            // ── edit history (only when editing an existing event) ──
            ColumnLayout {
                visible: root.editingEvent !== null && root.evHistory && root.evHistory.length > 0
                Layout.fillWidth: true; Layout.topMargin: Theme.spacing.small; spacing: 2
                FText { text: Fq.t("History"); color: root.cFaint; font.pixelSize: 12 }
                Repeater {
                    model: root.evHistory || []
                    delegate: FText {
                        Layout.fillWidth: true
                        text: "· " + (modelData.action || "changed")
                              + ((modelData.action === "edited" && modelData.changed && modelData.changed.length) ? " (" + modelData.changed.join(", ") + ")" : "")
                              + " by " + root.shortAuthor(modelData.author)
                              + " — " + Fq.fmtDateTime(new Date(modelData.at), "MMM d, hh:mm")
                        color: root.cSub; font.pixelSize: 12; elide: Text.ElideRight
                    }
                }
            }

            // Inline validation error (only while editable).
            FText {
                visible: !root.eventReadOnly && root.eventError() !== ""
                text: root.eventError()
                color: root.cYellow; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true
            }
            // Read-only reason (ADR 0013): say WHY you can't edit instead of a silent locked form.
            Rectangle {
                visible: root.eventReadOnly
                Layout.fillWidth: true; radius: 0
                color: Qt.rgba(1.0, 0.77, 0.19, 0.08); border.width: 1; border.color: root.cYellow
                implicitHeight: roLabel.implicitHeight + 2 * Theme.spacing.small
                ColumnLayout {
                    anchors.fill: parent; anchors.margins: Theme.spacing.small; spacing: 2
                    FText { text: Fq.t("🔒 Read-only"); color: root.cYellow; font.pixelSize: 12; font.weight: Theme.typography.weightMedium }
                    FText {
                        id: roLabel
                        text: root.readonlyReason(root.calById(root.editCalId), root.editingEvent)
                        color: root.cYellow; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true; Layout.topMargin: Theme.spacing.small; spacing: Theme.spacing.small
                FqButton { visible: root.editingEvent !== null && !root.eventReadOnly; text: Fq.t("Delete"); onClicked: root.deleteEvent() }
                FqButton { visible: root.editingEvent !== null && root.canAddTo(root.calById(root.editCalId)); text: Fq.t("Duplicate"); onClicked: root.duplicateEvent() }
                Item { Layout.fillWidth: true }
                FqButton { text: Fq.t("Cancel"); onClicked: eventPopup.close() }
                FqButton { visible: !root.eventReadOnly; text: root.editingEvent ? Fq.t("Save") : Fq.t("Create"); enabled: root.eventError() === ""; onClicked: root.saveEvent() }
            }
        }
        }
    }

    // ── date picker (month grid) — writes YYYY-MM-DD into a target Field ───────
    Popup {
        id: datePicker
        property var targetField: null
        property date pickMonth: new Date()
        function openFor(field, curText) {
            targetField = field
            var d = /^\d{4}-\d{2}-\d{2}$/.test((curText || "").trim()) ? new Date(curText.trim() + "T00:00:00") : new Date()
            pickMonth = new Date(d.getFullYear(), d.getMonth(), 1)
            open()
        }
        anchors.centerIn: Overlay.overlay
        width: 300; modal: true; padding: Theme.spacing.large
        background: Rectangle { radius: 0; color: root.cSurface; border.width: 1; border.color: root.cSurface2 }
        ColumnLayout {
            anchors.fill: parent; spacing: Theme.spacing.small
            RowLayout {
                Layout.fillWidth: true
                FqButton { text: "‹"; onClicked: datePicker.pickMonth = new Date(datePicker.pickMonth.getFullYear(), datePicker.pickMonth.getMonth() - 1, 1) }
                FText { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: root.monthNames[datePicker.pickMonth.getMonth()] + " " + datePicker.pickMonth.getFullYear(); color: root.cText; font.pixelSize: 15 }
                FqButton { text: "›"; onClicked: datePicker.pickMonth = new Date(datePicker.pickMonth.getFullYear(), datePicker.pickMonth.getMonth() + 1, 1) }
            }
            Row {
                Layout.alignment: Qt.AlignHCenter
                Repeater { model: root.weekDays; delegate: FText { width: 38; horizontalAlignment: Text.AlignHCenter; text: modelData.substring(0, 1); color: root.cFaint; font.pixelSize: 12 } }
            }
            Grid {
                columns: 7; Layout.alignment: Qt.AlignHCenter; rowSpacing: 2; columnSpacing: 2
                Repeater {
                    model: 42
                    delegate: Rectangle {
                        width: 38; height: 32; radius: 0
                        property date cd: {
                            var first = new Date(datePicker.pickMonth.getFullYear(), datePicker.pickMonth.getMonth(), 1)
                            var offset = (first.getDay() + 6) % 7
                            return new Date(first.getFullYear(), first.getMonth(), 1 - offset + index)
                        }
                        property bool inMonth: cd.getMonth() === datePicker.pickMonth.getMonth()
                        property bool today: root.sameDay(cd, new Date())
                        color: today ? root.cSurface : "transparent"
                        border.width: today ? 1 : 0; border.color: root.cBlue
                        FText { anchors.centerIn: parent; text: cd.getDate(); color: inMonth ? root.cText : root.cFaint; font.pixelSize: 12 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { if (datePicker.targetField) datePicker.targetField.text = root.fmtDateInput(cd); datePicker.close() } }
                    }
                }
            }
            FqButton { Layout.alignment: Qt.AlignRight; text: Fq.t("Cancel"); onClicked: datePicker.close() }
        }
    }

    // ── time picker (hour + minute columns) — writes HH:MM into a target Field ─
    Popup {
        id: timePicker
        property var targetField: null
        property int selHour: 9
        property int selMin: 0
        function openFor(field, curText) {
            targetField = field
            var m = /^(\d{1,2}):(\d{2})$/.exec((curText || "").trim())
            selHour = m ? Math.max(0, Math.min(23, parseInt(m[1]))) : 9
            selMin = m ? Math.max(0, Math.min(59, parseInt(m[2]))) : 0
            open()
        }
        anchors.centerIn: Overlay.overlay
        width: 260; height: 340; modal: true; padding: Theme.spacing.large
        background: Rectangle { radius: 0; color: root.cSurface; border.width: 1; border.color: root.cSurface2 }
        ColumnLayout {
            anchors.fill: parent; spacing: Theme.spacing.small
            FText { text: Fq.t("Pick time"); color: root.cText; font.pixelSize: 15; font.weight: Theme.typography.weightMedium }
            RowLayout {
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: Theme.spacing.small
                ListView {
                    id: hourList; Layout.fillWidth: true; Layout.fillHeight: true; clip: true
                    model: 24; currentIndex: timePicker.selHour
                    ScrollBar.vertical: ScrollBar {}
                    delegate: Rectangle {
                        width: ListView.view.width; height: 30; radius: 0
                        color: timePicker.selHour === index ? root.cBlue : "transparent"
                        FText { anchors.centerIn: parent; text: root.pad(index); color: timePicker.selHour === index ? root.cBase : root.cText; font.pixelSize: 13 }
                        MouseArea { anchors.fill: parent; onClicked: timePicker.selHour = index }
                    }
                }
                FText { text: ":"; color: root.cText; font.pixelSize: 18 }
                ListView {
                    id: minList; Layout.fillWidth: true; Layout.fillHeight: true; clip: true
                    model: 12; currentIndex: Math.round(timePicker.selMin / 5)
                    ScrollBar.vertical: ScrollBar {}
                    delegate: Rectangle {
                        width: ListView.view.width; height: 30; radius: 0
                        property int mv: index * 5
                        color: timePicker.selMin === mv ? root.cBlue : "transparent"
                        FText { anchors.centerIn: parent; text: root.pad(index * 5); color: timePicker.selMin === mv ? root.cBase : root.cText; font.pixelSize: 13 }
                        MouseArea { anchors.fill: parent; onClicked: timePicker.selMin = mv }
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                FqButton { text: Fq.t("Cancel"); onClicked: timePicker.close() }
                FqButton { text: Fq.t("Set"); onClicked: { if (timePicker.targetField) timePicker.targetField.text = root.pad(timePicker.selHour) + ":" + root.pad(timePicker.selMin); timePicker.close() } }
            }
        }
    }

    // ── identities popup (loam ADR 0004: service in loam_core, UI here) ────────
    property string newIdentityLabel: ""
    property bool keysOpen: false          // the key manager is for later; folded by default
    Popup {
        id: identitiesPopup
        anchors.centerIn: Overlay.overlay
        width: 540; modal: true; padding: Theme.spacing.large
        background: Rectangle { radius: 0; color: root.cSurface; border.width: 1; border.color: root.cSurface2 }
        onOpened: youName.text = root.myName()
        ColumnLayout {
            width: parent.width; spacing: Theme.spacing.medium
            DText { text: (Fq.t("Who you are")).toUpperCase(); color: root.cText; size: 30 }
            // you, as the collective sees you
            RowLayout { Layout.fillWidth: true; spacing: Theme.spacing.small
                Field { id: youName; objectName: "youName"; Layout.fillWidth: true; placeholderText: Fq.t("Your name, as the collective sees it"); onAccepted: root.setMyName(text) }
                FqButton { text: Fq.t("Save"); onClicked: root.setMyName(youName.text) } }
            Repeater { model: root.freqCals
                delegate: FText { required property var modelData; Layout.fillWidth: true; font.pixelSize: 12; color: root.cSub; textFormat: Text.PlainText
                    text: (modelData.name || "—") + ": " + Fq.t(Nights.roleOf(modelData) || "viewer") } }
            RowLayout { Layout.fillWidth: true; spacing: 12
                FText { Layout.fillWidth: true; font.pixelSize: 12; color: root.cSub; wrapMode: Text.Wrap
                    text: Fq.t("You added %1 events and %2 things in the Network. You can edit or remove all of them.", [root.myEventsCount(), root.myNetCount()]) }
                Link { text: Fq.t("see mine →"); onClicked: root.showOnlyMine() } }
            // there's no server account: what "logging out" means here
            Sec { label: Fq.t("Leaving and logging out") }
            FText { Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: 12; color: root.cText
                text: Fq.t("There's no account on a server: you are you on this computer, with your keys kept in Loam. To log out, lock Loam in Basecamp: nothing can be signed as you until you unlock it, and changes made meanwhile wait on this computer. To leave a collective's calendar, use ✕ next to it: it goes from this computer, and an organiser can also take you off its members. Someone else on this computer should use their own computer account.") }
            FText { Layout.fillWidth: true; font.pixelSize: 12; color: root.hd.unlocked ? root.cLime : root.cYellow
                text: !root.hd.exists ? Fq.t("Loam: no main identity yet (this computer's own key signs).") : root.hd.unlocked ? Fq.t("Loam: unlocked, you're signed in.") : Fq.t("Loam: locked, you're logged out. Unlock it in Basecamp to sign again.") }
            Sec { label: Fq.t("Keys on this computer"); action: root.keysOpen ? Fq.t("hide") : Fq.t("show"); onAct: root.keysOpen = !root.keysOpen }
            ColumnLayout { visible: root.keysOpen; Layout.fillWidth: true; spacing: Theme.spacing.medium
                FText { text: Fq.t("Keys live in loam_core and never leave it. ★ = default for new calendars — tap an identity to make it the default.")
                    color: root.cFaint; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                Repeater {
                    model: root.identities
                    RowLayout {
                        Layout.fillWidth: true; spacing: Theme.spacing.small
                        MouseArea {
                            Layout.fillWidth: true; implicitHeight: idCol.implicitHeight; cursorShape: Qt.PointingHandCursor
                            onClicked: { root.loamAsync("setDefaultIdentityId", [modelData.id], function () { root.refreshIdentities() }) }
                            ColumnLayout {
                                id: idCol; width: parent.width; spacing: 0
                                FText {
                                    text: (modelData.id === root.defaultIdentityId ? "★ " : "  ") + modelData.label
                                          + "  ·  " + (modelData.kind === "keycard" ? "💳 Keycard" : modelData.kind)
                                    color: root.cText; font.pixelSize: 13
                                }
                                FText { text: (modelData.address || "").substring(0, 14) + "…" + (modelData.address || "").slice(-4); color: root.cFaint; font.pixelSize: 12; font.family: "monospace" }
                            }
                        }
                        FqButton {
                            visible: modelData.kind === "soft"; text: "✎"
                            onClicked: { root.renameTargetId = modelData.id; renameField.text = modelData.label; idRenamePopup.open() }
                        }
                        FqButton {
                            visible: modelData.kind === "soft" || modelData.kind === "keycard"; text: "✕"
                            // Guarded: removing an identity you sign calendars with orphans them (you can no
                            // longer author there). Confirm + warn how many, instead of firing immediately.
                            onClicked: {
                                root.idRemoveId = modelData.id; root.idRemoveKind = modelData.kind
                                root.idRemoveLabel = modelData.label; root.idRemoveAddr = modelData.address || ""
                                idRemovePopup.open()
                            }
                        }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true; Layout.topMargin: Theme.spacing.small; spacing: Theme.spacing.small
                    Field { id: newIdField; Layout.fillWidth: true; placeholderText: Fq.t("new software identity name"); text: root.newIdentityLabel; onTextChanged: root.newIdentityLabel = text }
                    FqButton {
                        text: Fq.t("+ Add")
                        onClicked: { root.loamAsync("addSoftIdentity", [newIdField.text.trim() || "Identity"], function () { root.refreshIdentities() }); newIdField.text = "" }
                    }
                }
                // Enrol a physical Keycard as a loam identity (loam owns all keycard logic; scala just
                // triggers it + shows the overlay). One card = one identity across phone + desktop.
                RowLayout {
                    Layout.fillWidth: true; spacing: Theme.spacing.small
                    Field { id: kcLabelField; Layout.fillWidth: true; placeholderText: Fq.t("Keycard identity name") }
                    FqButton {
                        text: Fq.t("💳 Enroll Keycard")
                        onClicked: { root.coreAsync("enrollKeycard", [kcLabelField.text.trim() || "My Keycard", "scala"]); kcLabelField.text = ""; identitiesPopup.close() }
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true; Layout.topMargin: Theme.spacing.small
                Item { Layout.fillWidth: true }
                FqButton { text: Fq.t("Close"); onClicked: identitiesPopup.close() }
            }
        }
    }

    // ── rename a soft identity ───────────────────────────────────────────────
    Popup {
        id: idRenamePopup
        anchors.centerIn: Overlay.overlay
        width: 360; modal: true; padding: Theme.spacing.large
        background: Rectangle { radius: 0; color: root.cSurface; border.width: 1; border.color: root.cSurface2 }
        ColumnLayout {
            width: parent.width; spacing: Theme.spacing.medium
            FText { text: Fq.t("Rename identity"); color: root.cText; font.pixelSize: 16; font.weight: Theme.typography.weightMedium }
            Field { id: renameField; Layout.fillWidth: true; placeholderText: Fq.t("Identity name") }
            RowLayout {
                Layout.fillWidth: true; spacing: Theme.spacing.small
                Item { Layout.fillWidth: true }
                FqButton { text: Fq.t("Cancel"); onClicked: idRenamePopup.close() }
                FqButton {
                    text: Fq.t("Save")
                    onClicked: {
                        var nm = renameField.text.trim()
                        if (nm.length && root.renameTargetId) root.loamAsync("renameSoftIdentity", [root.renameTargetId, nm], function () { root.refreshIdentities() })
                        idRenamePopup.close()
                    }
                }
            }
        }
    }

    // ── confirm identity removal (warns if it signs calendars → orphans them) ─
    Popup {
        id: idRemovePopup
        anchors.centerIn: Overlay.overlay
        width: 400; modal: true; padding: Theme.spacing.large
        background: Rectangle { radius: 0; color: root.cSurface; border.width: 1; border.color: root.cSurface2 }
        readonly property int owned: root.identitySignsCount(root.idRemoveAddr)
        ColumnLayout {
            width: parent.width; spacing: Theme.spacing.medium
            FText { text: Fq.t("Remove “") + root.idRemoveLabel + "”?"; color: root.cText; font.pixelSize: 16; font.weight: Theme.typography.weightMedium; wrapMode: Text.WordWrap; Layout.fillWidth: true }
            FText {
                Layout.fillWidth: true; wrapMode: Text.WordWrap; font.pixelSize: 13
                color: idRemovePopup.owned > 0 ? root.cRed : root.cFaint
                text: idRemovePopup.owned > 0
                    ? "⚠️ This identity signs " + idRemovePopup.owned + " calendar" + (idRemovePopup.owned === 1 ? "" : "s") + " on this device. Removing it orphans them — you won't be able to author there until you rebind another identity (a calendar's ⚙ → Signs as)."
                    : (root.idRemoveKind === "keycard"
                        ? "Forgets this Keycard on this device. The card itself is unchanged; re-enrol to use it again."
                        : "This soft identity's key is deleted from loam_core and cannot be recovered.")
            }
            RowLayout {
                Layout.fillWidth: true; spacing: Theme.spacing.small
                Item { Layout.fillWidth: true }
                FqButton { text: Fq.t("Cancel"); onClicked: idRemovePopup.close() }
                FqButton {
                    text: idRemovePopup.owned > 0 ? Fq.t("Remove anyway") : Fq.t("Remove")
                    onClicked: {
                        root.loamAsync(root.idRemoveKind === "keycard" ? "removeKeycardIdentity" : "removeSoftIdentity", [root.idRemoveId],
                                       function () { root.refreshIdentities(); root.refresh() })
                        idRemovePopup.close()
                    }
                }
            }
        }
    }

    // "Appear as" (ADR 0022): which Loam identity a NEW or JOINED calendar signs with. Shown only when
    // Loam has a root. "ctx" = a new identity just for this calendar (default, unlinkable), "main" =
    // the identity family and friends know, "other" = one of this device's classic identities.
    readonly property var appearChoices: [
        { k: "ctx",   title: Fq.t("A new identity just for this calendar"), desc: Fq.t("Nobody can link it to your other calendars. Recommended.") },
        { k: "main",  title: Fq.t("My main identity"), desc: Fq.t("The one your family and friends know — for a household calendar.") },
        { k: "other", title: Fq.t("Another identity on this device"), desc: Fq.t("A device, software or Keycard identity, as before.") }
    ]
    component AppearChooser: ColumnLayout {
        id: ac
        property string sel: "ctx"
        signal pick(string k)
        spacing: Theme.spacing.small
        FText { text: Fq.t("Appear as"); color: root.cFaint; font.pixelSize: 12 }
        Repeater {
            model: root.appearChoices
            Rectangle {
                Layout.fillWidth: true
                radius: 0
                color: ac.sel === modelData.k ? root.cSurface : "transparent"
                border.width: 1
                border.color: ac.sel === modelData.k ? root.cBlue : root.cSurface2
                implicitHeight: acRow.implicitHeight + 2 * Theme.spacing.small
                RowLayout {
                    id: acRow
                    anchors.left: parent.left; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    anchors.margins: Theme.spacing.small; spacing: Theme.spacing.small
                    Rectangle {
                        Layout.alignment: Qt.AlignTop; width: 16; height: 16; radius: 0; color: "transparent"
                        border.width: 2; border.color: ac.sel === modelData.k ? root.cBlue : root.cSurface2
                        Rectangle { anchors.centerIn: parent; width: 8; height: 8; radius: 0; color: root.cBlue; visible: ac.sel === modelData.k }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 0
                        FText { text: modelData.title; color: root.cText; font.pixelSize: 13 }
                        FText { text: modelData.desc; color: root.cSub; font.pixelSize: 12; Layout.fillWidth: true; wrapMode: Text.WordWrap }
                    }
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: ac.pick(modelData.k) }
            }
        }
        FText { textFormat: Text.PlainText
            visible: !root.hd.unlocked && ac.sel !== "other"
            text: Fq.t("Loam is locked. Unlock your identity in Loam — until then your changes here wait on this device.")
            color: root.cYellow; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true }
    }
    property string newCalAppear: "ctx"
    property string joinAppear: "ctx"
    // The identity argument for createCalendar / handleShareLink: a Loam HD binding, or a classic id.
    function appearArg(appear, legacyId) { return (root.hd.exists && appear !== "other") ? "loam:" + appear : legacyId }

    // ── new-calendar popup ───────────────────────────────────────────────────
    property string newCalTier: "closed"    // access tier (ADR 0019): closed | open | collaborative — default Closed
    property string newCalIdentity: ""      // "author as" (loam identity) — "" = pick createDefaultOwner
    // The owner a NEW calendar gets when the user hasn't explicitly tapped a chip: the global default —
    // UNLESS that default is a keycard. A keycard must be an EXPLICIT choice, never the silent default,
    // or a keycard-default user is forced into a card tap just to create a calendar (and, pre-fix, trapped
    // in the sign overlay). Mirrors loam's own "a keycard default never silently signs" rule. Soft/device
    // defaults are still honored (WYSIWYG). Re-evaluates when identities/default change.
    readonly property string createDefaultOwner: {
        var d = root.defaultIdentityId
        for (var i = 0; i < root.identities.length; i++)
            if (root.identities[i].id === d) return root.identities[i].kind === "keycard" ? "device" : d
        return d
    }
    property string joinIdentity: ""         // "author as" for a joined calendar
    property bool joinBusy: false            // a handleShareLink call is in flight (no double join)
    property string ncNewType: "text"   // staged field type in the new-calendar add-row
    // Add a custom field to the NEW-calendar schema (mirrors addSchemaField).
    function addNcField() {
        var k = ncNewKey.text.trim()
        if (k === "") return
        var opts = []
        if (root.ncNewType === "enum") {
            var parts = ncNewOptions.text.split(",")
            for (var i = 0; i < parts.length; i++) { var p = parts[i].trim(); if (p.length) opts.push(p) }
        }
        newCalSchemaModel.append({ key: k, label: ncNewLabel.text.trim() || k, ftype: root.ncNewType, opts: JSON.stringify(opts) })
        ncNewKey.text = ""; ncNewLabel.text = ""; ncNewOptions.text = ""; root.ncNewType = "text"
    }
    Popup {
        id: newCalPopup
        anchors.centerIn: Overlay.overlay
        width: 500; modal: true; padding: Theme.spacing.large
        background: Rectangle { radius: 0; color: root.cSurface; border.width: 1; border.color: root.cSurface2 }
        onOpened: {
            newCalName.text = ""; newCalDesc.text = ""; root.newCalTier = "closed"; root.newCalIdentity = ""; root.newCalAppear = "ctx"
            root.refreshHd()
            newCalSchemaModel.clear(); ncNewKey.text = ""; ncNewLabel.text = ""; ncNewOptions.text = ""; root.ncNewType = "text"
        }
        function createNow() {
            // core returns are double-JSON-encoded — unwrap with j() (like getIdentity/
            // listCalendars) or the id comes back quoted and updateCalendarMeta targets the
            // WRONG calendar, so description/custom-fields silently never save on create.
            // Color is DERIVED from the calendar id (calColor), never chosen — pass "".
            // Bind the RESOLVED owner — the explicit pick, or (nothing picked) createDefaultOwner
            // (the global default, but never silently a keycard). WYSIWYG: the highlighted chip owns +
            // signs the calendar; a keycard only owns it if the user explicitly taps it.
            if (root.creatingCal) return
            var calName = newCalName.text.trim(), calOwner = root.appearArg(root.newCalAppear, (root.newCalIdentity || root.createDefaultOwner))
            var sch = []
            for (var i = 0; i < newCalSchemaModel.count; i++) {
                var it = newCalSchemaModel.get(i)
                var e = { key: it.key, label: it.label, type: it.ftype }
                var o = JSON.parse(it.opts || "[]")
                if (it.ftype === "enum") e.options = o
                sch.push(e)
            }
            var d = newCalDesc.text.trim()
            // Fold up the create-time meta in one cal.meta write. `open` only needs writing
            // when Restricted (open defaults to true in the fold).
            var meta = {}
            if (d !== "") meta.description = d
            if (sch.length > 0) meta.schema = sch
            // Access tier (ADR 0019) → the {open,collab} pair. Closed needs open:false written
            // explicitly (the fold defaults open=true); collaborative writes both true.
            var tm = root.calTierMeta(root.newCalTier)
            meta.open = tm.open
            meta.collab = tm.collab
            root.creatingCal = true
            root.coreAsync("createCalendar", [calName, "", calOwner], function (r) {
                root.creatingCal = false
                var id = String(root.j(r, ""))
                newCalPopup.close()
                if (id === "") { root.refresh(); root.notify(Fq.t("Couldn't create the calendar."), true); return }
                if (Object.keys(meta).length > 0) root.coreAsync("updateCalendarMeta", [id, JSON.stringify(meta)], function () { root.refresh() })
                else root.refresh()
            })
        }
        ColumnLayout {
            anchors.fill: parent; spacing: Theme.spacing.small

            DText { text: (Fq.t("New calendar")).toUpperCase(); color: root.cText; size: 30 }

            Flickable {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(contentHeight, 520)
                contentWidth: width; contentHeight: newCalBody.implicitHeight
                clip: true
                ScrollBar.vertical: ScrollBar {}
                ColumnLayout {
                    id: newCalBody
                    width: parent.width; spacing: Theme.spacing.small

                    FText { text: Fq.t("Name"); color: root.cFaint; font.pixelSize: 12 }
                    Field { id: newCalName; Layout.fillWidth: true; placeholderText: Fq.t("Calendar name") }

                    FText { text: Fq.t("Description"); color: root.cFaint; font.pixelSize: 12 }
                    Field { id: newCalDesc; Layout.fillWidth: true; placeholderText: Fq.t("Optional description") }

                    AppearChooser {
                        visible: root.hd.exists; Layout.fillWidth: true
                        sel: root.newCalAppear; onPick: function (k) { root.newCalAppear = k }
                    }
                    // Author as — which loam identity OWNS + signs this calendar (loam ADR 0004).
                    FText { text: Fq.t("Author as"); color: root.cFaint; font.pixelSize: 12
                        visible: !root.hd.exists || root.newCalAppear === "other" }
                    Flow {
                        visible: !root.hd.exists || root.newCalAppear === "other"
                        Layout.fillWidth: true; spacing: Theme.spacing.small
                        Repeater {
                            model: root.identities
                            Rectangle {
                                // selected = explicitly picked, or (nothing picked yet) the default. Inlined
                                // like the working field-type chips so the binding re-evaluates on click.
                                radius: 0
                                color: (root.newCalIdentity === modelData.id || (root.newCalIdentity === "" && modelData.id === root.createDefaultOwner)) ? root.cBlue : root.cSurface
                                border.width: 1
                                border.color: (root.newCalIdentity === modelData.id || (root.newCalIdentity === "" && modelData.id === root.createDefaultOwner)) ? root.cBlue : root.cSurface2
                                implicitHeight: chipT.implicitHeight + 10; implicitWidth: chipT.implicitWidth + 22
                                FText { id: chipT; anchors.centerIn: parent; text: Fq.t(modelData.label); font.pixelSize: 12; color: root.cText }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.newCalIdentity = modelData.id }
                            }
                        }
                    }
                    FText { text: Fq.t("This identity owns the calendar and signs its events."); color: root.cFaint; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true
                        visible: !root.hd.exists || root.newCalAppear === "other" }
                    // Explain the divergence when the global default is a Keycard: we pre-select This device
                    // so creating a calendar doesn't force a card tap. Pick the Keycard chip to own it with the card.
                    FText {
                        visible: root.createDefaultOwner !== root.defaultIdentityId && root.newCalIdentity === "" && (!root.hd.exists || root.newCalAppear === "other")
                        text: Fq.t("Your default is a 🔑 Keycard — new calendars use This device unless you pick the card, so you're not asked to tap on every calendar.")
                        color: root.cFaint; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true
                    }

                    Rectangle { Layout.fillWidth: true; height: 1; color: root.cSurface2; Layout.topMargin: 4 }

                    // ── custom fields editor (same as Calendar settings) ──
                    FText { text: Fq.t("Custom fields"); color: root.cText; font.pixelSize: 14; font.weight: Theme.typography.weightMedium }
                    FText {
                        visible: newCalSchemaModel.count === 0
                        text: Fq.t("Optional. Add typed fields to collect extra info on each event (venue, lineup…). You can also edit these later in the calendar's ⚙ settings.")
                        color: root.cFaint; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true
                    }
                    Repeater {
                        model: newCalSchemaModel
                        delegate: Rectangle {
                            Layout.fillWidth: true; implicitHeight: 34; radius: 0; color: root.cMantle
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: Theme.spacing.small; anchors.rightMargin: Theme.spacing.small; spacing: Theme.spacing.small
                                FText { text: (model.label || model.key); color: root.cText; font.pixelSize: 13; Layout.fillWidth: true; elide: Text.ElideRight }
                                FText { text: model.ftype; color: root.cSub; font.pixelSize: 12 }
                                FText {
                                    text: "✕"; color: root.cFaint; font.pixelSize: 14
                                    MouseArea { anchors.fill: parent; anchors.margins: -4; onClicked: newCalSchemaModel.remove(index) }
                                }
                            }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true; spacing: Theme.spacing.small
                        Field { id: ncNewKey; Layout.fillWidth: true; placeholderText: "key" }
                        Field { id: ncNewLabel; Layout.fillWidth: true; placeholderText: "label" }
                    }
                    Flow {
                        Layout.fillWidth: true; spacing: 6
                        Repeater {
                            model: root.fieldTypes
                            delegate: Rectangle {
                                height: 26; radius: 0; width: ncTLbl.width + 18
                                color: root.ncNewType === modelData ? root.cSurface : root.cBase
                                border.width: 1; border.color: root.ncNewType === modelData ? root.cBlue : root.cSurface2
                                FText { id: ncTLbl; anchors.centerIn: parent; text: modelData; color: root.cText; font.pixelSize: 12 }
                                MouseArea { anchors.fill: parent; onClicked: root.ncNewType = modelData }
                            }
                        }
                    }
                    Field {
                        id: ncNewOptions
                        visible: root.ncNewType === "enum"
                        Layout.fillWidth: true; placeholderText: Fq.t("enum options (comma-separated)")
                    }
                    FqButton { text: Fq.t("+ Add field"); enabled: ncNewKey.text.trim().length > 0; onClicked: root.addNcField() }

                    ListModel { id: newCalSchemaModel }
                }
            }

            // Access — one 3-way tier (ADR 0019 ladder: Closed→Open→Collaborative) instead of two
            // independent toggles, so the off-ladder "collaborative + closed" combo can't be created.
            FText { text: Fq.t("Access"); color: root.cFaint; font.pixelSize: 12; Layout.topMargin: Theme.spacing.small }
            Repeater {
                model: root.accessTiers
                Rectangle {
                    Layout.fillWidth: true
                    radius: 0
                    color: (root.newCalTier === modelData.tier) ? root.cSurface : "transparent"
                    border.width: 1
                    border.color: (root.newCalTier === modelData.tier) ? root.cBlue : root.cSurface2
                    implicitHeight: ncTierRow.implicitHeight + 2 * Theme.spacing.small
                    RowLayout {
                        id: ncTierRow
                        anchors.left: parent.left; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                        anchors.margins: Theme.spacing.small; spacing: Theme.spacing.small
                        Rectangle {
                            Layout.alignment: Qt.AlignTop; width: 16; height: 16; radius: 0; color: "transparent"
                            border.width: 2; border.color: (root.newCalTier === modelData.tier) ? root.cBlue : root.cSurface2
                            Rectangle { anchors.centerIn: parent; width: 8; height: 8; radius: 0; color: root.cBlue; visible: root.newCalTier === modelData.tier }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 0
                            FText { text: modelData.title; color: root.cText; font.pixelSize: 13 }
                            FText { text: modelData.desc; color: root.cSub; font.pixelSize: 12; Layout.fillWidth: true; wrapMode: Text.WordWrap }
                        }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.newCalTier = modelData.tier }
                }
            }

            // Signatures-required — the fold DROPS any unsigned event (ADR 0015). The core enforces

            RowLayout {
                Layout.fillWidth: true; Layout.topMargin: Theme.spacing.small
                Item { Layout.fillWidth: true }
                FqButton { text: Fq.t("Cancel"); onClicked: newCalPopup.close() }
                FqButton {
                    text: Fq.t("Create"); enabled: newCalName.text.trim().length > 0
                    onClicked: newCalPopup.createNow()
                }
            }
        }
    }

    // ── per-calendar settings popup (name/description, schema, roles) ──────────
    property string setCalId: ""
    property string calSetIdentity: ""      // the identity currently signing setCalId (for the rebind chips)
    property string setNewType: "text"      // staged field type in the add-row
    property string setNewRole: "editor"    // staged role in the add-member row
    property bool creatingCal: false         // a createCalendar call is in flight (no double create)

    function openCalSettings(cal) {
        setCalId = cal.id
        root.loadCalendarIdentity(cal.id)   // which identity signs my events here (rebindable)
        setName.text = cal.name || ""
        setDesc.text = cal.description || ""
        setSchemaModel.clear()
        var sch = (cal.schema && cal.schema.length) ? cal.schema : []
        for (var i = 0; i < sch.length; i++) {
            setSchemaModel.append({
                key: sch[i].key, label: sch[i].label || sch[i].key,
                ftype: sch[i].type || "text", opts: JSON.stringify(sch[i].options || [])
            })
        }
        setNewKey.text = ""; setNewLabel.text = ""; setNewOptions.text = ""; root.setNewType = "text"
        setNewMember.text = ""; root.setNewRole = "editor"
        root.setSaveError = ""
        calSettingsPopup.open()
    }
    function addSchemaField() {
        var k = setNewKey.text.trim()
        if (k === "") return
        var opts = []
        if (root.setNewType === "enum") {
            var parts = setNewOptions.text.split(",")
            for (var i = 0; i < parts.length; i++) { var p = parts[i].trim(); if (p.length) opts.push(p) }
        }
        setSchemaModel.append({
            key: k, label: setNewLabel.text.trim() || k,
            ftype: root.setNewType, opts: JSON.stringify(opts)
        })
        setNewKey.text = ""; setNewLabel.text = ""; setNewOptions.text = ""; root.setNewType = "text"
    }
    property string setSaveError: ""
    function saveCalSettings() {
        root.setSaveError = ""
        var sch = []
        for (var i = 0; i < setSchemaModel.count; i++) {
            var it = setSchemaModel.get(i)
            var e = { key: it.key, label: it.label, type: it.ftype }
            var o = JSON.parse(it.opts || "[]")
            if (it.ftype === "enum") e.options = o
            sch.push(e)
        }
        var wantKeys = []
        for (var k = 0; k < sch.length; k++) wantKeys.push(sch[k].key)
        wantKeys.sort()
        var savedId = setCalId
        root.coreAsync("updateCalendarMeta", [savedId, JSON.stringify({ name: setName.text.trim(), description: setDesc.text.trim(), schema: sch })], function () {
            // VERIFY the core actually persisted it, against a FRESH listCalendars. An out-of-date core
            // silently no-ops updateCalendarMeta (added in scala 0.7.0), so a save would appear to
            // succeed but vanish — surface that instead of failing quietly.
            root.coreAsync("listCalendars", [], function (raw) {
                var cals = root.j(raw, []), now = null
                for (var c = 0; c < cals.length; c++) if (cals[c].id === savedId) now = cals[c]
                var gotKeys = []
                if (now && now.schema) for (var g = 0; g < now.schema.length; g++) gotKeys.push(now.schema[g].key)
                gotKeys.sort()
                root.refresh()
                if (JSON.stringify(gotKeys) !== JSON.stringify(wantKeys)) {
                    root.setSaveError = "Couldn't save — your Scala core module looks out of date. Update 'scala' to 0.8.0 in the package manager (custom fields need core 0.7.0+), then try again."
                    return // keep the popup open so the message is seen
                }
                calSettingsPopup.close()
            })
        })
    }
    // Members = owner (not removable) + each roles entry.
    function membersFor(calId) {
        var c = calById(calId); if (!c) return []
        var out = []
        if (c.owner) out.push({ id: c.owner, role: "owner", removable: false })
        var r = c.roles || {}
        for (var key in r) { if (key === c.owner) continue; out.push({ id: key, role: r[key], removable: true }) }
        return out
    }
    function canManage(calId) {
        var c = calById(calId); if (!c) return false
        var a = root.addrFor(c); if (c.owner && c.owner === a) return true
        var r = c.roles || {}
        return r[a] === "editor" || r[a] === "admin"
    }
    // Add by identity (ADR 0022): an identity link (loam://id?pub=…; the core computes the address
    // from the key, so a typo can't grant a role to nobody) or a plain 0x address.
    property bool memberBusy: false
    function addMember() {
        var id = setNewMember.text.trim(); if (id === "" || root.memberBusy) return
        var role = root.setNewRole
        root.memberBusy = true
        root.coreAsync("addMemberByIdentity", [setCalId, id, role], function (r) {
            root.memberBusy = false
            var res = root.j(r, null)
            if (!res || !res.ok) { root.notify(Fq.t("Couldn't add: ") + ((res && res.error) ? res.error : Fq.t("no answer from the Scala core")), true); return }
            setNewMember.text = ""
            root.refresh(); root.notify(Fq.t("Added ") + root.shortAuthor(res.member) + " as " + role + ".", false)
        })
    }
    function removeMember(id) {
        if (root.memberBusy) return
        root.memberBusy = true
        root.coreAsync("removeMember", [setCalId, id], function (r) {
            root.memberBusy = false
            var ok = root.j(r, false) === true
            root.refresh(); root.notify(ok ? Fq.t("Removed ") + root.shortAuthor(id) + "." : Fq.t("Couldn't remove the member."), !ok)
        })
    }
    // ── invite tickets (ADR 0022) ──
    property bool inviteBusy: false
    function invitesFor(calId) {
        var c = calById(calId); if (!c || !c.invites) return []
        var out = [], links = c.inviteLinks || {}
        for (var t in c.invites) out.push({ ticket: t, role: c.invites[t], link: links[t] || "" })
        return out
    }
    function createInvite(role) {
        if (root.inviteBusy) return
        root.inviteBusy = true
        var calId = root.setCalId
        root.coreAsync("createInvite", [calId, role], function (r) {
            root.inviteBusy = false
            var res = root.j(r, null)
            if (!res || !res.ok) { root.notify(Fq.t("Couldn't create the invite: ") + ((res && res.error) ? res.error : Fq.t("no answer from the Scala core")), true); return }
            root.refresh()
            root.openInviteLink(root.calById(calId), role, res.link)
        })
    }
    function openInviteLink(cal, role, link) {
        root.shareCal = cal
        root.shareIsInvite = true
        shareTitle.text = "Invite as " + role + " — " + ((cal && cal.name) ? cal.name : "calendar")
        shareStatus.text = "Whoever opens this link first becomes " + (role === "editor" ? "an editor" : "a viewer")
            + ". Share it privately, and withdraw it in ⚙ if it goes unused."
        root.setShareQr(link)
        sharePopup.open()
    }
    function revokeInvite(ticket) {
        if (root.inviteBusy) return
        root.inviteBusy = true
        root.coreAsync("revokeInvite", [root.setCalId, ticket], function (r) {
            root.inviteBusy = false
            var ok = root.j(r, false) === true
            root.refresh(); root.notify(ok ? Fq.t("Invite withdrawn.") : Fq.t("Couldn't withdraw the invite."), !ok)
        })
    }
    function claimText(c) {
        var st = (c && c.claim) ? (c.claim.state || "") : ""
        if (st === "waiting") return "Waiting for your invite to sync…" + (c.claim.note ? " (" + c.claim.note + ")" : "")
        if (st === "posted") return "Invite sent — your role shows once it has synced."
        if (st === "" || st === "redeemed") return ""
        return c.claim.note || ("Invite: " + st)
    }

    Popup {
        id: calSettingsPopup
        anchors.centerIn: Overlay.overlay
        width: 500; modal: true; padding: Theme.spacing.large
        background: Rectangle { radius: 0; color: root.cSurface; border.width: 1; border.color: root.cSurface2 }
        ColumnLayout {
            anchors.fill: parent; spacing: Theme.spacing.small

            DText { text: (Fq.t("Calendar settings")).toUpperCase(); color: root.cText; size: 30 }

            // scrollable body — this popup can get tall
            Flickable {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(contentHeight, 520)
                id: settingsFlick
                contentWidth: width; contentHeight: settingsBody.implicitHeight
                clip: true
                ScrollBar.vertical: ScrollBar {}
                ColumnLayout {
                    id: settingsBody
                    width: parent.width; spacing: Theme.spacing.small

                    FText { text: Fq.t("Name"); color: root.cFaint; font.pixelSize: 12 }
                    Field { id: setName; Layout.fillWidth: true; placeholderText: Fq.t("Calendar name") }

                    FText { text: Fq.t("Description"); color: root.cFaint; font.pixelSize: 12 }
                    Field { id: setDesc; Layout.fillWidth: true; placeholderText: Fq.t("Optional description") }

                    Rectangle { Layout.fillWidth: true; height: 1; color: root.cSurface2; Layout.topMargin: 4 }

                    // ── signing identity (rebind) — which of MY identities signs my events here. The
                    // OWNER is fixed at creation; this only changes who I author as. Tapping a Keycard
                    // makes my future writes need a card tap.
                    FText { text: Fq.t("Signs as"); color: root.cText; font.pixelSize: 14; font.weight: Theme.typography.weightMedium }
                    // A calendar bound to a Loam identity keeps it (switching would cost your role here).
                    FText { textFormat: Text.PlainText
                        visible: { var c = root.calById(root.setCalId); return !!c && !!c.binding }
                        text: { var c = root.calById(root.setCalId); if (!c || !c.binding) return ""
                                var a = root.calAddr[c.id] || ""
                                return root.bindingLabel(c.binding) + " (Loam) · " + (a ? root.shortAuthor(a) : "unlock Loam to see the address") }
                        color: root.cText; font.pixelSize: 13; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                    Flow {
                        visible: { var c = root.calById(root.setCalId); return !c || !c.binding }
                        Layout.fillWidth: true; spacing: Theme.spacing.small
                        Repeater {
                            model: root.identities
                            Rectangle {
                                radius: 0
                                color: (root.calSetIdentity === modelData.id) ? root.cBlue : root.cSurface
                                border.width: 1
                                border.color: (root.calSetIdentity === modelData.id) ? root.cBlue : root.cSurface2
                                implicitHeight: setIdChipT.implicitHeight + 10; implicitWidth: setIdChipT.implicitWidth + 22
                                FText { id: setIdChipT; anchors.centerIn: parent
                                    text: (modelData.kind === "keycard" ? "🔑 " : "") + modelData.label; font.pixelSize: 12; color: root.cText }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: { root.calSetIdentity = modelData.id; root.loamAsync("bindContainer", [root.setCalId, modelData.id], function () { root.refresh() }) } }
                            }
                        }
                    }
                    FText { textFormat: Text.PlainText
                        text: { var c = root.calById(root.setCalId); return (c && c.binding) ? Fq.t("Your Loam identity for this calendar is fixed: your role here belongs to it.")
                                                                                       : "Changes who signs your future events on this calendar; the owner is unchanged." }
                        color: root.cFaint; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true }

                    Rectangle { Layout.fillWidth: true; height: 1; color: root.cSurface2; Layout.topMargin: 4 }

                    // ── custom fields editor ──
                    FText { text: Fq.t("Custom fields"); color: root.cText; font.pixelSize: 14; font.weight: Theme.typography.weightMedium }
                    FText {
                        visible: setSchemaModel.count === 0
                        text: Fq.t("No custom fields yet. Add one below to collect extra info on each event.")
                        color: root.cFaint; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true
                    }
                    Repeater {
                        model: setSchemaModel
                        delegate: Rectangle {
                            Layout.fillWidth: true; implicitHeight: 34; radius: 0; color: root.cMantle
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: Theme.spacing.small; anchors.rightMargin: Theme.spacing.small; spacing: Theme.spacing.small
                                FText { text: (model.label || model.key); color: root.cText; font.pixelSize: 13; Layout.fillWidth: true; elide: Text.ElideRight }
                                FText { text: model.ftype; color: root.cSub; font.pixelSize: 12 }
                                FText {
                                    text: "✕"; color: root.cFaint; font.pixelSize: 14
                                    MouseArea { anchors.fill: parent; anchors.margins: -4; onClicked: setSchemaModel.remove(index) }
                                }
                            }
                        }
                    }

                    // add-field row
                    RowLayout {
                        Layout.fillWidth: true; spacing: Theme.spacing.small
                        Field { id: setNewKey; Layout.fillWidth: true; placeholderText: "key" }
                        Field { id: setNewLabel; Layout.fillWidth: true; placeholderText: "label" }
                    }
                    Flow {
                        Layout.fillWidth: true; spacing: 6
                        Repeater {
                            model: root.fieldTypes
                            delegate: Rectangle {
                                height: 26; radius: 0; width: tLbl.width + 18
                                color: root.setNewType === modelData ? root.cSurface : root.cBase
                                border.width: 1; border.color: root.setNewType === modelData ? root.cBlue : root.cSurface2
                                FText { id: tLbl; anchors.centerIn: parent; text: modelData; color: root.cText; font.pixelSize: 12 }
                                MouseArea { anchors.fill: parent; onClicked: root.setNewType = modelData }
                            }
                        }
                    }
                    Field {
                        id: setNewOptions
                        visible: root.setNewType === "enum"
                        Layout.fillWidth: true; placeholderText: Fq.t("enum options (comma-separated)")
                    }
                    FqButton { text: Fq.t("+ Add field"); enabled: setNewKey.text.trim().length > 0; onClicked: root.addSchemaField() }

                    Rectangle { Layout.fillWidth: true; height: 1; color: root.cSurface2; Layout.topMargin: 4 }

                    // ── sharing & roles ──
                    FText { text: Fq.t("Sharing & roles"); color: root.cText; font.pixelSize: 14; font.weight: Theme.typography.weightMedium }
                    // Access tier (ADR 0019) — one 3-way choice (Closed→Open→Collaborative) instead of
                    // independent Open/Collaborative toggles, so the off-ladder "collaborative + closed"
                    // combo can't be produced. Same widget as the New-calendar dialog. Owner/editor only.
                    ColumnLayout {
                        visible: root.canManage(root.setCalId)
                        Layout.fillWidth: true; spacing: Theme.spacing.small
                        FText { text: Fq.t("Access"); color: root.cFaint; font.pixelSize: 12 }
                        Repeater {
                            model: root.accessTiers
                            Rectangle {
                                Layout.fillWidth: true
                                radius: 0
                                color: (root.calTierOf(root.calById(root.setCalId)) === modelData.tier) ? root.cSurface : "transparent"
                                border.width: 1
                                border.color: (root.calTierOf(root.calById(root.setCalId)) === modelData.tier) ? root.cBlue : root.cSurface2
                                implicitHeight: setTierRow.implicitHeight + 2 * Theme.spacing.small
                                RowLayout {
                                    id: setTierRow
                                    anchors.left: parent.left; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                    anchors.margins: Theme.spacing.small; spacing: Theme.spacing.small
                                    Rectangle {
                                        Layout.alignment: Qt.AlignTop; width: 16; height: 16; radius: 0; color: "transparent"
                                        border.width: 2; border.color: (root.calTierOf(root.calById(root.setCalId)) === modelData.tier) ? root.cBlue : root.cSurface2
                                        Rectangle { anchors.centerIn: parent; width: 8; height: 8; radius: 0; color: root.cBlue; visible: root.calTierOf(root.calById(root.setCalId)) === modelData.tier }
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 0
                                        FText { text: modelData.title; color: root.cText; font.pixelSize: 13 }
                                        FText { text: modelData.desc; color: root.cFaint; font.pixelSize: 12; Layout.fillWidth: true; wrapMode: Text.WordWrap }
                                    }
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.coreAsync("updateCalendarMeta", [root.setCalId, JSON.stringify(root.calTierMeta(modelData.tier))], function () { root.refresh() }) } }
                            }
                        }
                    }
                    FText {
                        text: Fq.t("Invite people with a one-time link, or add someone by their identity. Editors can edit any event; viewers are read-only.")
                        color: root.cFaint; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true
                    }
                    FText { textFormat: Text.PlainText
                        visible: text !== ""
                        text: root.claimText(root.calById(root.setCalId))
                        color: root.cYellow; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true
                    }

                    FText {
                        visible: { var c = root.calById(root.setCalId); return !!c && c.rolesConfigured === false }
                        text: Fq.t("No members yet — anyone with the calendar link can add events (and edit their own). Invite an editor to let someone edit everyone's; a viewer for read-only.")
                        color: root.cYellow; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true
                    }

                    // ── Members: owner + roles ──
                    FText { text: Fq.t("Members"); color: root.cFaint; font.pixelSize: 12 }
                    Repeater {
                        model: root.membersFor(root.setCalId)
                        delegate: Rectangle {
                            Layout.fillWidth: true; implicitHeight: 34; radius: 0; color: root.cMantle
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: Theme.spacing.small; anchors.rightMargin: Theme.spacing.small; spacing: Theme.spacing.small
                                FText { textFormat: Text.PlainText
                                    text: root.shortAuthor(modelData.id) + (modelData.id === root.addrFor(root.calById(root.setCalId)) ? Fq.t("  (you)") : "")
                                    color: root.cText; font.pixelSize: 13; Layout.fillWidth: true; elide: Text.ElideRight }
                                FText { text: modelData.role; color: root.cSub; font.pixelSize: 12 }
                                FText { textFormat: Text.PlainText
                                    visible: modelData.removable && root.canManage(root.setCalId)
                                    text: Fq.t("Remove"); color: root.memberBusy ? root.cFaint : root.cRed; font.pixelSize: 12
                                    MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; enabled: !root.memberBusy
                                        onClicked: root.removeMember(modelData.id) }
                                }
                            }
                        }
                    }

                    // ── Pending invites (folded `invites`) ──
                    FText { text: Fq.t("Pending invites"); color: root.cFaint; font.pixelSize: 12
                        visible: root.invitesFor(root.setCalId).length > 0 }
                    Repeater {
                        model: root.invitesFor(root.setCalId)
                        delegate: Rectangle {
                            Layout.fillWidth: true; implicitHeight: 34; radius: 0; color: root.cMantle
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: Theme.spacing.small; anchors.rightMargin: Theme.spacing.small; spacing: Theme.spacing.small
                                FText { text: Fq.t("Invite · ") + root.shortAuthor(modelData.ticket)
                                    color: root.cText; font.pixelSize: 13; Layout.fillWidth: true; elide: Text.ElideRight }
                                FText { text: modelData.role; color: root.cSub; font.pixelSize: 12 }
                                FText { textFormat: Text.PlainText
                                    visible: modelData.link !== ""
                                    text: Fq.t("Link"); color: root.cBlue; font.pixelSize: 12
                                    MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor
                                        onClicked: root.openInviteLink(root.calById(root.setCalId), modelData.role, modelData.link) }
                                }
                                FText { textFormat: Text.PlainText
                                    visible: root.canManage(root.setCalId)
                                    text: Fq.t("Revoke"); color: root.inviteBusy ? root.cFaint : root.cRed; font.pixelSize: 12
                                    MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; enabled: !root.inviteBusy
                                        onClicked: root.revokeInvite(modelData.ticket) }
                                }
                            }
                        }
                    }

                    // ── Invite + add by identity (owner/editor only) ──
                    RowLayout {
                        visible: root.canManage(root.setCalId)
                        Layout.fillWidth: true; spacing: Theme.spacing.small
                        FqButton { text: Fq.t("Invite as editor"); enabled: !root.inviteBusy; onClicked: root.createInvite("editor") }
                        FqButton { text: Fq.t("Invite as viewer"); enabled: !root.inviteBusy; onClicked: root.createInvite("viewer") }
                        Item { Layout.fillWidth: true }
                    }
                    ColumnLayout {
                        visible: root.canManage(root.setCalId)
                        Layout.fillWidth: true; spacing: Theme.spacing.small
                        FText { text: Fq.t("Add by identity"); color: root.cFaint; font.pixelSize: 12 }
                        Field { id: setNewMember; Layout.fillWidth: true; placeholderText: Fq.t("loam://id?pub=… or a 0x… address") }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 6
                            Repeater {
                                model: ["editor", "viewer"]
                                delegate: Rectangle {
                                    height: 26; radius: 0; width: rLbl.width + 18
                                    color: root.setNewRole === modelData ? root.cSurface : root.cBase
                                    border.width: 1; border.color: root.setNewRole === modelData ? root.cBlue : root.cSurface2
                                    FText { id: rLbl; anchors.centerIn: parent; text: modelData; color: root.cText; font.pixelSize: 12 }
                                    MouseArea { anchors.fill: parent; onClicked: root.setNewRole = modelData }
                                }
                            }
                            Item { Layout.fillWidth: true }
                            FqButton { text: "Add"; enabled: setNewMember.text.trim().length > 0 && !root.memberBusy; onClicked: root.addMember() }
                        }
                    }
                }
            }

            ListModel { id: setSchemaModel }

            FText {
                visible: root.setSaveError !== ""
                text: root.setSaveError
                color: root.cYellow; font.pixelSize: 12; wrapMode: Text.WordWrap
                Layout.fillWidth: true; Layout.topMargin: Theme.spacing.small
            }
            RowLayout {
                Layout.fillWidth: true; Layout.topMargin: Theme.spacing.small; spacing: Theme.spacing.small
                FText { text: Fq.t("iCalendar"); color: root.cFaint; font.pixelSize: 12; Layout.alignment: Qt.AlignVCenter }
                FqButton { text: Fq.t("Export .ics"); onClicked: { calSettingsPopup.close(); icsSaveDialog.open() } }
                FqButton { text: Fq.t("Import .ics"); onClicked: { calSettingsPopup.close(); icsOpenDialog.open() } }
                Item { Layout.fillWidth: true }
            }
            RowLayout {
                Layout.fillWidth: true; Layout.topMargin: Theme.spacing.small; spacing: Theme.spacing.small
                Item { Layout.fillWidth: true }
                FqButton { text: Fq.t("Cancel"); onClicked: calSettingsPopup.close() }
                FqButton { text: Fq.t("Save"); onClicked: root.saveCalSettings() }
            }
        }
    }

    // ── join popup ─────────────────────────────────────────────────────────
    Popup {
        id: joinPopup
        anchors.centerIn: Overlay.overlay
        width: 420; modal: true; padding: Theme.spacing.large
        background: Rectangle { radius: 0; color: root.cSurface; border.width: 1; border.color: root.cSurface2 }
        onOpened: { joinLink.text = ""; joinName.text = availStore.name; root.joinIdentity = ""; root.joinAppear = "ctx"; root.joinBusy = false; root.refreshHd() }
        // A Freequencies invite code (ADR 0017) joins every calendar of the collective at once.
        readonly property var code: Invites.isCode(joinLink.text) ? Invites.decode(joinLink.text) : null
        readonly property bool codeExpired: !!code && code.ok && Invites.expired(code.invite, Date.now())
        onCodeChanged: if (code && code.ok) root.joinAppear = "main"   // one identity across the collective's calendars
        ColumnLayout {
            anchors.fill: parent; spacing: Theme.spacing.small
            DText { text: (Fq.t("Join with an invite")).toUpperCase(); color: root.cText; size: 30 }
            FText { text: Fq.t("Paste the invite you were sent. Freequencies is invite-only: ask an organiser if you don't have one."); color: root.cFaint; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true }
            Field { id: joinLink; Layout.fillWidth: true; placeholderText: Fq.t("fqinv1.… (or a scala:// link)") }
            FText { textFormat: Text.PlainText
                visible: !!joinPopup.code
                text: !joinPopup.code ? "" : !joinPopup.code.ok ? Fq.t(joinPopup.code.error)
                    : joinPopup.codeExpired ? Fq.t("This invite expired on %1. Ask for a new one.", [Fq.fmtDate(new Date(joinPopup.code.invite.exp), "ddd d MMM")])
                    : Fq.t("%1 invites you to %2 as %3. Joins: %4. Expires %5.", [joinPopup.code.invite.by || Fq.t("Someone"), joinPopup.code.invite.collective || Fq.t("their collective"),
                        Fq.t(Invites.roleOf(joinPopup.code.invite.role).title).toLowerCase(), joinPopup.code.invite.links.map(function (l) { return l.name || "?" }).join(", "),
                        Fq.fmtDate(new Date(joinPopup.code.invite.exp), "ddd d MMM")])
                color: joinPopup.code && joinPopup.code.ok && !joinPopup.codeExpired ? root.cText : root.cRed
                font.pixelSize: 13; wrapMode: Text.WordWrap; Layout.fillWidth: true }
            FText { text: Fq.t("Your name, as the collective will see it"); color: root.cFaint; font.pixelSize: 12; visible: !!joinPopup.code && joinPopup.code.ok && !joinPopup.codeExpired }
            Field { id: joinName; Layout.fillWidth: true; visible: !!joinPopup.code && joinPopup.code.ok && !joinPopup.codeExpired; placeholderText: Fq.t("Name or nickname") }
            FText { textFormat: Text.PlainText
                visible: !joinPopup.code && joinLink.text.indexOf("&inv=") >= 0
                text: Fq.t("This is an invite: you'll get the offered role under the identity you appear as. Calendars you already joined keep their identity.")
                color: root.cSub; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true }
            AppearChooser {
                visible: root.hd.exists; Layout.fillWidth: true; Layout.topMargin: Theme.spacing.small
                sel: root.joinAppear; onPick: function (k) { root.joinAppear = k }
            }
            // Author as — which identity signs YOUR events on this calendar (owner stays the inviter).
            FText { text: Fq.t("Author as"); color: root.cFaint; font.pixelSize: 12; Layout.topMargin: Theme.spacing.small
                visible: !root.hd.exists || root.joinAppear === "other" }
            Flow {
                visible: !root.hd.exists || root.joinAppear === "other"
                Layout.fillWidth: true; spacing: Theme.spacing.small
                Repeater {
                    model: root.identities
                    Rectangle {
                        radius: 0
                        color: (root.joinIdentity === modelData.id || (root.joinIdentity === "" && modelData.id === root.defaultIdentityId)) ? root.cBlue : root.cSurface
                        border.width: 1
                        border.color: (root.joinIdentity === modelData.id || (root.joinIdentity === "" && modelData.id === root.defaultIdentityId)) ? root.cBlue : root.cSurface2
                        implicitHeight: jChipT.implicitHeight + 10; implicitWidth: jChipT.implicitWidth + 22
                        FText { id: jChipT; anchors.centerIn: parent; text: Fq.t(modelData.label); font.pixelSize: 12; color: root.cText }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.joinIdentity = modelData.id }
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true; Layout.topMargin: Theme.spacing.small
                Item { Layout.fillWidth: true }
                FqButton { text: Fq.t("Cancel"); onClicked: joinPopup.close() }
                FqButton {
                    text: Fq.t("Join"); enabled: joinLink.text.trim().length > 0 && !root.joinBusy && (!joinPopup.code || (joinPopup.code.ok && !joinPopup.codeExpired))
                    onClicked: {
                        if (root.joinBusy) return
                        if (joinPopup.code) {
                            var inv = joinPopup.code.invite
                            joinPopup.close()
                            root.joinWithInvite(inv, joinName.text.trim(), root.joinAppear, root.joinIdentity)
                            return
                        }
                        root.joinBusy = true
                        var link = joinLink.text.trim(), isInvite = link.indexOf("&inv=") >= 0
                        joinPopup.close()
                        root.coreAsync("handleShareLink", [link, root.appearArg(root.joinAppear, (root.joinIdentity || root.defaultIdentityId))], function (r) {
                            root.joinBusy = false
                            var ok = root.j(r, false) === true
                            root.refresh()
                            root.notify(!ok ? Fq.t("Couldn't join — check the link.")
                                        : (isInvite ? "Calendar joined — your role arrives once the invite has synced." : "Calendar joined."), !ok)
                        })
                    }
                }
            }
        }
    }

    // ── share popup (link + a real QR the phone can scan) ─────────────────────
    property var qrData: null    // { n, cells } from core qrMatrix
    property var shareCal: null  // the calendar being shared (for "add snapshot")
    property bool shareIsInvite: false   // the popup shows an invite link (ADR 0022): no snapshot button
    property int snapPolls: 0
    function b64url(s) { return Qt.btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "") }
    function setShareQr(link) {
        var text = (typeof link === "string" ? link : "")
        shareLink.text = text
        root.qrData = null
        qrCanvas.requestPaint()
        if (text === "") return
        root.coreAsync("qrMatrix", [text], function (r) {
            if (shareLink.text !== text) return          // a newer link replaced this one
            var m = root.j(r, null)
            if (m && m.ok && m.n && m.cells && m.cells.length >= m.n * m.n) root.qrData = { n: m.n, cells: m.cells }
            qrCanvas.requestPaint()
        })
    }
    function openShare(cal) {
        root.shareCal = cal
        root.shareIsInvite = false
        shareTitle.text = cal.name || "calendar"
        shareStatus.text = ""
        root.setShareQr("")
        sharePopup.open()
        root.coreAsync("generateShareLink", [cal.id], function (r) {
            if (root.shareCal && root.shareCal.id === cal.id) root.setShareQr(root.j(r, ""))
        })
    }
    // ADR 0020: write a snapshot of this calendar, then rebuild the invite with &snap=<pointer>&stor=<codex spr>
    // so a joining phone bootstraps from Storage instead of a full-log sync. The CID arrives async → poll.
    function shareWithSnapshot() {
        if (!root.shareCal) return
        shareStatus.text = "Creating snapshot…"
        root.coreAsync("snapshotCalendar", [root.shareCal.id, "1000"], function (raw) {  // small epoch → just-seeded events are in a completed cut
            var res = root.j(raw, null)
            if (!res || res.ok === false) {
                shareStatus.text = "Snapshot failed: " + ((res && res.error) ? res.error : "no response from the core")
                return
            }
            shareStatus.text = res.status === "restarting storage"
                ? "Restarting storage to announce the mesh address…"
                : "Creating snapshot…"
            root.snapPolls = 0
            snapPollTimer.start()
        })
    }
    Timer {
        id: snapPollTimer; interval: 1200; repeat: true
        property bool busy: false
        onTriggered: {
            if (busy || !root.shareCal) return
            busy = true
            root.snapPolls++
            var calId = root.shareCal.id
            root.coreAsync("getSnapshotPointer", [calId], function (raw) {
                snapPollTimer.busy = false
                var p = root.j(raw, null)
                if (p && p.cid) {
                    snapPollTimer.stop()
                    root.coreAsync("getStorageSpr", [], function (r1) {
                        var spr = root.j(r1, "")
                        root.coreAsync("getStorageExtip", [], function (r2) {  // what the running node announces
                            var ext = root.j(r2, "")
                            root.coreAsync("generateShareLink", [calId], function (r3) {
                                var base = root.j(r3, "")
                                var link = base + "&snap=" + root.b64url(JSON.stringify(p)) + (spr ? "&stor=" + root.b64url(spr) : "")
                                shareStatus.text = "Snapshot ready — " + (p.count || 0) + " events · "
                                    + (ext ? "reachable at " + ext : "⚠ this device announces no address; a phone may not reach it")
                                    + (spr ? "" : " · no SPR")
                                if (root.shareCal && root.shareCal.id === calId) root.setShareQr(link)
                            })
                        })
                    })
                } else if (root.snapPolls > 75) {  // ~90 s: covers a storage restart before the upload
                    snapPollTimer.stop(); shareStatus.text = "Snapshot timed out — is Logos Storage running?"
                }
            })
        }
    }
    Popup {
        id: sharePopup
        anchors.centerIn: Overlay.overlay
        width: 520; modal: true; padding: Theme.spacing.large
        background: Rectangle { radius: 0; color: root.cSurface; border.width: 1; border.color: root.cSurface2 }
        onOpened: qrCanvas.requestPaint()
        ColumnLayout {
            anchors.fill: parent; spacing: Theme.spacing.small
            DText { id: shareTitle; text: ("").toUpperCase(); color: root.cText; size: 30 }
            FText { text: Fq.t("Scan this on the phone, or copy the link:"); color: root.cFaint; font.pixelSize: 12 }
            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                width: 440; height: 440; radius: 0; color: "#ffffff"
                visible: root.qrData !== null
                Canvas {
                    id: qrCanvas; anchors.fill: parent; anchors.margins: 12
                    onPaint: {
                        var ctx = getContext("2d"); ctx.reset()
                        ctx.fillStyle = "#ffffff"; ctx.fillRect(0, 0, width, height)
                        var d = root.qrData; if (!d || !d.n) return
                        var cell = width / d.n; ctx.fillStyle = "#000000"
                        for (var y = 0; y < d.n; y++)
                            for (var x = 0; x < d.n; x++)
                                if (d.cells[y * d.n + x])
                                    ctx.fillRect(Math.floor(x * cell), Math.floor(y * cell), Math.ceil(cell), Math.ceil(cell))
                    }
                }
            }
            Field { id: shareLink; Layout.fillWidth: true; readOnly: true; selectByMouse: true }
            FText { id: shareStatus; text: ""; visible: text !== ""; color: root.cFaint; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true }
            RowLayout {
                Layout.fillWidth: true; Layout.topMargin: Theme.spacing.small
                FqButton { text: Fq.t("＋ Snapshot"); visible: !root.shareIsInvite; onClicked: root.shareWithSnapshot() }
                Item { Layout.fillWidth: true }
                FqButton { text: Fq.t("Copy"); enabled: shareLink.text !== ""; onClicked: { shareLink.selectAll(); shareLink.copy(); shareLink.deselect(); root.notify(Fq.t("Link copied."), false) } }
                FqButton { text: Fq.t("Close"); onClicked: sharePopup.close() }
            }
        }
    }

    // ── delete calendar (with confirm) ─────────────────────────────────────────
    property var pendingDeleteCal: null
    function confirmDeleteCalendar(cal) { pendingDeleteCal = cal; deletePopup.open() }
    function deleteCalendar() {
        if (!pendingDeleteCal) return
        var id = pendingDeleteCal.id
        root.coreAsync("deleteCalendar", [id], function () { root.refresh() })
        if (filterCalId === id) filterCalId = ""
        pendingDeleteCal = null
        deletePopup.close()
    }
    Popup {
        id: deletePopup
        anchors.centerIn: Overlay.overlay
        width: 380; modal: true; padding: Theme.spacing.large
        background: Rectangle { radius: 0; color: root.cSurface; border.width: 1; border.color: root.cSurface2 }
        ColumnLayout {
            anchors.fill: parent; spacing: Theme.spacing.small
            readonly property bool owns: !!root.pendingDeleteCal && Nights.roleOf(root.pendingDeleteCal) === "owner"
            DText { text: (parent.owns ? Fq.t("Delete calendar?") : Fq.t("Leave calendar?")).toUpperCase(); color: root.cText; size: 30 }
            FText {
                text: parent.owns
                    ? Fq.t("Remove \"") + (root.pendingDeleteCal ? (root.pendingDeleteCal.name || "calendar") : "") + Fq.t("\" from this device. Its local events are deleted. Peers who joined keep their own copy.")
                    : Fq.t("Leave “%1”? It goes from this computer; the others keep it. To come back you'll need a new invite. An organiser can also take you off its members.", [root.pendingDeleteCal ? (root.pendingDeleteCal.name || "") : ""])
                color: root.cFaint; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true
            }
            RowLayout {
                Layout.fillWidth: true; Layout.topMargin: Theme.spacing.small
                Item { Layout.fillWidth: true }
                FqButton { text: Fq.t("Cancel"); onClicked: { root.pendingDeleteCal = null; deletePopup.close() } }
                FqButton { text: Nights.roleOf(root.pendingDeleteCal) === "owner" ? Fq.t("Delete") : Fq.t("Leave"); onClicked: root.deleteCalendar() }
            }
        }
    }
    // Confirm before deleting an event (destructive, and a recurring master takes the whole series).
    Popup {
        id: deleteEventPopup
        anchors.centerIn: Overlay.overlay
        width: 380; modal: true; padding: Theme.spacing.large
        background: Rectangle { radius: 0; color: root.cSurface; border.width: 1; border.color: root.cSurface2 }
        ColumnLayout {
            anchors.fill: parent; spacing: Theme.spacing.small
            DText { text: (Fq.t("Delete event?")).toUpperCase(); color: root.cText; size: 30 }
            FText {
                text: Fq.t("Delete \"") + (root.editingEvent ? (root.editingEvent.title || Fq.t("(untitled)")) : "")
                    + "\"" + ((root.editingEvent && root.editingEvent.recur) ? " and its whole repeating series" : "")
                    + ". This can't be undone."
                color: root.cFaint; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true
            }
            RowLayout {
                Layout.fillWidth: true; Layout.topMargin: Theme.spacing.small
                Item { Layout.fillWidth: true }
                FqButton { text: Fq.t("Cancel"); onClicked: deleteEventPopup.close() }
                FqButton { text: Fq.t("Delete"); onClicked: root.doDeleteEvent() }
            }
        }
    }

    // ── diagnostics popup (connection + events) ──────────────────────────────
    property var diag: null
    function loadDiag() { root.coreAsync("diagnostics", [], function (r) { root.diag = root.j(r, null) }) }
    function openDiag() { root.loadDiag(); diagPopup.open() }
    Popup {
        id: diagPopup
        anchors.centerIn: Overlay.overlay
        width: 460; height: 460; modal: true; padding: Theme.spacing.large
        background: Rectangle { radius: 0; color: root.cSurface; border.width: 1; border.color: root.cSurface2 }
        onOpened: root.loadDiag()
        ColumnLayout {
            anchors.fill: parent; spacing: Theme.spacing.small
            DText { text: (Fq.t("Diagnostics")).toUpperCase(); color: root.cText; size: 30 }

            RowLayout {
                Layout.fillWidth: true; spacing: Theme.spacing.medium
                Rectangle { width: 10; height: 10; radius: 0; color: (root.diag && root.diag.nodeReady) ? root.cGreen : root.cYellow; Layout.alignment: Qt.AlignVCenter }
                FText { text: (root.diag && root.diag.nodeReady) ? Fq.t("Delivery node connected") : Fq.t("Node not ready"); color: root.cText; font.pixelSize: 14 }
                Item { Layout.fillWidth: true }
                FqButton { text: Fq.t("Refresh"); onClicked: root.loadDiag() }
            }
            FText {
                text: root.diag ? (Fq.t("delivery: ") + (root.diag.deliveryStatus || Fq.t("(none)")) + Fq.t("   ·   context ready: ") + (root.diag.ctxReady ? "yes" : Fq.t("NO"))) : "—"
                color: root.cSub; font.pixelSize: 12
            }
            FText {
                text: root.diag ? (root.diag.calendarCount + Fq.t(" calendar(s) · ") + root.diag.eventCount + Fq.t(" event(s) total")) : "—"
                color: root.cSub; font.pixelSize: 12
            }
            FText {
                text: root.diag ? (Fq.t("data: ") + (root.diag.dataDir || "?")) : ""
                color: root.cFaint; font.pixelSize: 12; elide: Text.ElideMiddle; Layout.fillWidth: true
            }
            FText { text: Fq.t("Your identity (share this to be added to a calendar)"); color: root.cFaint; font.pixelSize: 12 }
            RowLayout {
                Layout.fillWidth: true; spacing: Theme.spacing.small
                Field { id: diagIdField; text: root.diag ? (root.diag.identity || root.myIdentity || Fq.t("(none)")) : root.myIdentity; Layout.fillWidth: true; readOnly: true; selectByMouse: true }
                FqButton { text: Fq.t("Copy"); onClicked: { diagIdField.selectAll(); diagIdField.copy() } }
            }

            FText { text: Fq.t("Per-calendar sync"); color: root.cFaint; font.pixelSize: 12; Layout.topMargin: Theme.spacing.small }
            ListView {
                Layout.fillWidth: true; Layout.fillHeight: true; clip: true
                model: (root.diag && root.diag.calendars) ? root.diag.calendars : []
                spacing: 4
                delegate: Rectangle {
                    width: ListView.view.width; height: 40; radius: 0; color: root.cMantle
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: Theme.spacing.small; anchors.rightMargin: Theme.spacing.small; spacing: Theme.spacing.small
                        Rectangle { width: 8; height: 8; radius: 0; color: modelData.syncing ? root.cGreen : root.cFaint }
                        FText { text: modelData.name || modelData.id; color: root.cText; font.pixelSize: 13; Layout.fillWidth: true; elide: Text.ElideRight }
                        FText { text: (modelData.events || 0) + Fq.t(" ev"); color: root.cFaint; font.pixelSize: 12 }
                        FText { text: Fq.t(modelData.shared ? (modelData.syncing ? "syncing" : "offline") : "local"); color: modelData.syncing ? root.cGreen : root.cFaint; font.pixelSize: 12 }
                    }
                }
            }
            RowLayout { Layout.fillWidth: true; Item { Layout.fillWidth: true } FqButton { text: Fq.t("Close"); onClicked: diagPopup.close() } }
        }
    }

    // ── Keycard overlay (scala ADR 0017) — shown while a card tap is pending, or on failure ──────
    Popup {
        id: keycardOverlay
        anchors.centerIn: Overlay.overlay
        width: 420; modal: true; closePolicy: Popup.NoAutoClose; padding: Theme.spacing.large
        background: Rectangle { radius: 0; color: root.cSurface; border.width: 1; border.color: root.cSurface2 }
        readonly property bool failed: root.kc && root.kc.phase === "failed"
        readonly property bool enrolling: root.kc && root.kc.purpose === "enroll"
        ColumnLayout {
            width: parent.width; spacing: Theme.spacing.medium
            FText {
                text: keycardOverlay.failed ? Fq.t("⚠️  Keycard error")
                      : (keycardOverlay.enrolling ? "💳  Enrolling your Keycard" : "💳  Sign with your Keycard")
                color: root.cText; font.pixelSize: 18; font.weight: Theme.typography.weightMedium
            }
            // A tiny rotating arc while pending (no BusyIndicator dependency).
            Rectangle {
                visible: !keycardOverlay.failed
                Layout.alignment: Qt.AlignHCenter
                width: 34; height: 34; radius: 0; color: "transparent"
                border.width: 3; border.color: root.cBlue
                Rectangle { width: 8; height: 8; radius: 0; color: root.cSurface; anchors.top: parent.top; anchors.horizontalCenter: parent.horizontalCenter; anchors.topMargin: -1 }
                RotationAnimation on rotation { from: 0; to: 360; duration: 1000; loops: Animation.Infinite; running: keycardOverlay.visible && !keycardOverlay.failed }
            }
            FText {
                Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter
                text: keycardOverlay.failed ? (root.kc.error || Fq.t("The Keycard operation failed."))
                      : "Hold your Keycard to the reader and approve the request in the Keycard UI (enter your PIN there)."
                color: keycardOverlay.failed ? root.cRed : root.cFaint; font.pixelSize: 13
            }
            RowLayout {
                Layout.fillWidth: true; Layout.topMargin: Theme.spacing.small
                Item { Layout.fillWidth: true }
                FqButton {
                    text: keycardOverlay.failed ? Fq.t("Close") : Fq.t("Cancel")
                    onClicked: { keycardOverlay.close(); if (root.kc && root.kc.ref) root.kcLastRef = root.kc.ref }
                }
            }
        }
    }
}
