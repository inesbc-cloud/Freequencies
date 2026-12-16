// Promo → Campaign planner: when each post goes out, on which channel, and whether it's out yet.
// One event at a time: its run-up as a strip (first post … show day … thank you), then the posts
// in phases (get it out there, build the hype, show week, show day, after). Each post opens the
// Asset creator on the right template. "This fortnight" lists what's due across every event.
// Posts are the night's ext kind "post" (#19), shared with everyone organising it; nothing is
// published from here: copy the caption, post it yourself, tick it.
// Artist side (ADR 0023): the same planner for your own release, a show you play, or a tour; the
// run-up counts back from the event's date (release day, the show, the first tour date).
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import ".."
import "../.."
import "../popups"
import "../lib/promo.js" as Promo
import "../lib/nights.js" as Nights
import "../lib/lineup.js" as Lineup
import "../lib/checklist.js" as Checklist
import "../lib/ext.js" as Ext

Rectangle {
    id: cv
    objectName: "campaignView"
    property var app
    color: Fq.ground
    signal makeAsset(string nightId, string tpl, string artist)
    readonly property bool artistSide: app.promoSide === "artist"
    property string kind: "release"        // artist side: release / gig / tour
    // a campaign already built keeps its kind when you add the missing stages
    readonly property string builtKind: { var ts = posts.map(function (p) { return p.d.tpl }); return ts.indexOf("tour") >= 0 ? "tour" : (ts.indexOf("release") >= 0 || ts.indexOf("outnow") >= 0) ? "release" : ts.indexOf("gig") >= 0 ? "gig" : "" }
    function build() { if (artistSide) app.planArtistCampaign(night, builtKind || kind, show); else app.planCampaign(night, names, show) }

    readonly property double now: app.nowTick
    readonly property double day: 86400000
    // upcoming Freequencies events (and the last few days', for the thank-you post)
    // a series counts from its next date, not from when it started
    function showOf(n) {
        if (!n || !(n.recur && n.recur.freq)) return n ? n.startTime : 0
        var o = app.expandEvents([n], now - 3 * day, now + 400 * day)
        return o.length ? o[0].startTime : n.startTime
    }
    readonly property var nights: app.freqNights.filter(function (n) { return showOf(n) >= now - 3 * cv.day })
                                                .sort(function (a, b) { return showOf(a) - showOf(b) })
    property string pickedId: ""            // "" = the next event; "all" = this fortnight
    readonly property bool all: pickedId === "all"
    readonly property var night: all ? null : ((pickedId ? app.eventById(pickedId) : null) || (nights.length ? nights[0] : null))
    readonly property bool canEdit: !!night && app.canEditNight(night)
    readonly property var posts: night ? Checklist.postsOf(night) : []
    readonly property double show: showOf(night)
    readonly property var phases: night ? Promo.byPhase(posts, show) : []
    readonly property var st: Promo.stats(posts, now)
    readonly property var names: night ? Lineup.lineupOf(night).filter(function (b) { return b.status !== "cancelled" }).map(function (b) { return app.kithName(b) }) : []
    readonly property int daysTo: night ? Promo.daysBefore(now, show) : 0
    // what's due across every event: late ones and the next 14 days, by day
    readonly property var fortnight: {
        var out = []
        nights.forEach(function (m) { var n = app.eventById(m.id) || m; Checklist.postsOf(n).forEach(function (p) {
            var w = Ext.num(p.d.when)
            if (p.d.done !== true && w !== null && w < now + 14 * cv.day) out.push({ n: n, p: p, w: w })
        }) })
        return out.sort(function (a, b) { return a.w - b.w })
    }

    function stateColor(s) { return s === "done" ? Fq.faint : s === "late" ? Fq.red : s === "soon" ? Fq.warn : Fq.sub }
    function toggle(n, p) {
        var d = {}; for (var k in p.d) d[k] = p.d[k]; d.done = !(p.d.done === true)
        app.postItem(n, { ns: "xyz.freequencies", kind: "post", target: n.id, id: p.id, data: d }, d.done ? Fq.t("Marked as posted") : "")
    }
    function editPost(n, p) { itemPopup.night = n; itemPopup.openFor("post", p) }
    function addPost() { itemPopup.night = cv.night; itemPopup.openFor("post", null) }
    function asset(n, p) { cv.makeAsset(n.id, Promo.tplOf(p.d) || "announce", Promo.artistOf(p.d)) }

    RowLayout {
        anchors.fill: parent; spacing: 0

        // ── events ──
        Rectangle {
            Layout.preferredWidth: 280; Layout.fillHeight: true; color: Fq.mantle
            Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Fq.line }
            ColumnLayout {
                anchors.fill: parent; anchors.margins: Fq.s4; spacing: 0
                DText { text: Fq.t("CAMPAIGNS"); size: 34; color: Fq.text; Layout.bottomMargin: Fq.s2 }
                SideSwitch { app: cv.app; Layout.fillWidth: true; Layout.bottomMargin: Fq.s3 }
                Repeater {
                    model: [{ id: "all", t: Fq.t("This fortnight"), sub: cv.fortnight.length ? Fq.t("%1 posts due", [cv.fortnight.length]) : Fq.t("nothing due") }]
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true; implicitHeight: 52
                        color: cv.all ? Fq.surface : (fam.containsMouse ? Fq.surface : "transparent")
                        Rectangle { visible: cv.all; width: 2; height: parent.height; color: Fq.lime }
                        Column { x: Fq.s3; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                            FText { text: modelData.t; font.weight: Font.Medium }
                            MText { text: modelData.sub; color: cv.fortnight.some(function (x) { return x.w < cv.now }) ? Fq.red : Fq.faint } }
                        MouseArea { id: fam; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: cv.pickedId = "all" }
                    }
                }
                Rectangle { Layout.fillWidth: true; height: 1; color: Fq.line; Layout.topMargin: Fq.s2; Layout.bottomMargin: Fq.s2 }
                FText { visible: cv.nights.length === 0; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub; text: Fq.t("No events yet. Add one with + Event.") }
                Flickable {
                    Layout.fillWidth: true; Layout.fillHeight: true; clip: true
                    contentWidth: width; contentHeight: elist.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar {}
                    Column {
                        id: elist; width: parent.width
                        Repeater {
                            model: cv.nights
                            delegate: Rectangle {
                                id: er
                                required property var modelData
                                readonly property var s: Promo.stats(Checklist.postsOf(cv.app.eventById(modelData.id) || modelData), cv.now)
                                readonly property bool on: !cv.all && !!cv.night && cv.night.id === modelData.id
                                width: elist.width; height: 56
                                color: on || erm.containsMouse ? Fq.surface : "transparent"
                                Rectangle { visible: er.on; width: 2; height: parent.height; color: Fq.lime }
                                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Fq.line }
                                RowLayout {
                                    x: Fq.s3; width: parent.width - Fq.s3 * 2; anchors.verticalCenter: parent.verticalCenter; spacing: Fq.s3
                                    DText { text: Fq.fmtDate(new Date(cv.showOf(er.modelData)), "dd.MM"); size: 24; color: er.on ? Fq.text : Fq.sub }
                                    ColumnLayout { Layout.fillWidth: true; spacing: 2
                                        FText { Layout.fillWidth: true; elide: Text.ElideRight; text: er.modelData.title || Fq.t("(untitled)"); font.pixelSize: 13 }
                                        RowLayout { spacing: 6
                                            Rectangle { visible: er.s.total > 0; implicitWidth: 48; implicitHeight: 2; color: Fq.rule
                                                Rectangle { height: 2; width: er.s.total ? parent.width * er.s.done / er.s.total : 0; color: Fq.lime } }
                                            MText { text: er.s.total ? er.s.done + "/" + er.s.total + (er.s.late ? "  " + Fq.t("%1 late", [er.s.late]) : "") : Fq.t("no campaign")
                                                    color: er.s.late ? Fq.red : Fq.faint } } }
                                }
                                MouseArea { id: erm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: cv.pickedId = er.modelData.id }
                            }
                        }
                    }
                }
            }
        }

        // ── the campaign ──
        Flickable {
            Layout.fillWidth: true; Layout.fillHeight: true; clip: true
            contentWidth: width; contentHeight: main.implicitHeight + Fq.s6
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {}
            ColumnLayout {
                id: main
                width: Math.min(parent.width - Fq.s6 * 2, 960); x: Fq.s6; y: Fq.s5; spacing: Fq.s2

                // ── this fortnight, across events ──
                ColumnLayout {
                    visible: cv.all; Layout.fillWidth: true; spacing: 0
                    MText { text: Fq.t("Every event"); caps: true; color: Fq.faint }
                    DText { text: Fq.t("THIS FORTNIGHT"); size: 44 }
                    FText { Layout.fillWidth: true; Layout.topMargin: Fq.s2; wrapMode: Text.Wrap; color: Fq.sub
                        text: cv.fortnight.length ? Fq.t("What has to go out in the next two weeks, and anything late. Tick a post once it's out.")
                                                  : Fq.t("Nothing due in the next two weeks. Pick an event on the left to plan its campaign.") }
                    Repeater {
                        model: cv.fortnight
                        delegate: ColumnLayout {
                            id: fr
                            required property var modelData
                            required property int index
                            readonly property bool newDay: index === 0 || new Date(cv.fortnight[index - 1].w).toDateString() !== new Date(modelData.w).toDateString()
                            readonly property bool late: modelData.w < cv.now
                            Layout.fillWidth: true; spacing: 0
                            Sec { visible: fr.newDay && !(fr.late && fr.index > 0 && cv.fortnight[fr.index - 1].w < cv.now)
                                  label: fr.late ? Fq.t("Late") : Promo.daysBefore(cv.now, fr.modelData.w) === 0 ? Fq.t("Today")
                                       : Promo.daysBefore(cv.now, fr.modelData.w) === 1 ? Fq.t("Tomorrow") : Fq.fmtDate(new Date(fr.modelData.w), "dddd d MMMM") }
                            PostRow { view: cv; n: fr.modelData.n; p: fr.modelData.p; showEvent: true; Layout.fillWidth: true }
                        }
                    }
                }

                // ── one event ──
                ColumnLayout {
                    visible: !cv.all && !!cv.night; Layout.fillWidth: true; spacing: 0
                    RowLayout {
                        Layout.fillWidth: true; spacing: Fq.s4
                        ColumnLayout { Layout.fillWidth: true; spacing: 0
                            MText { caps: true; color: Fq.faint
                                text: cv.night ? [Fq.fmtDate(new Date(cv.show), "dddd d MMMM"), Nights.fieldOf(cv.night, "venue") || cv.night.location || ""].filter(function (x) { return !!x }).join("  ·  ") : "" }
                            DText { Layout.fillWidth: true; elide: Text.ElideRight; text: cv.night ? (cv.night.title || Fq.t("(untitled)")).toUpperCase() : ""; size: 44 } }
                        ColumnLayout { spacing: 0; Layout.alignment: Qt.AlignBottom
                            DText { Layout.alignment: Qt.AlignRight; size: 44; color: cv.daysTo >= 0 ? Fq.lime : Fq.faint
                                text: cv.daysTo > 0 ? "T-" + cv.daysTo : cv.daysTo === 0 ? Fq.t("TONIGHT") : Fq.t("DONE") }
                            MText { Layout.alignment: Qt.AlignRight; color: cv.st.late ? Fq.red : Fq.faint
                                text: cv.st.total ? Fq.t("%1 of %2 out", [cv.st.done, cv.st.total]) + (cv.st.late ? "  ·  " + Fq.t("%1 late", [cv.st.late]) : "") : "" } }
                    }

                    // the run-up as a strip: one tick per post, show day and today marked
                    Item {
                        id: strip
                        visible: cv.posts.length > 0
                        Layout.fillWidth: true; Layout.topMargin: Fq.s5; implicitHeight: 54
                        readonly property double t0: Math.min(cv.night ? cv.show - 30 * cv.day : 0, cv.posts.reduce(function (m, p) { var w = Ext.num(p.d.when); return w !== null && w < m ? w : m }, 9e15))
                        readonly property double t1: cv.night ? cv.show + 2 * cv.day : 1
                        function xOf(t) { return Math.max(0, Math.min(1, (t - t0) / Math.max(1, t1 - t0))) * width }
                        Rectangle { y: 24; width: parent.width; height: 1; color: Fq.rule }
                        Rectangle { x: 0; y: 24; width: Math.max(0, strip.xOf(Math.min(cv.now, strip.t1))); height: 1; color: Fq.lime; opacity: 0.7 }
                        Repeater {
                            model: cv.posts
                            delegate: Rectangle {
                                required property var modelData
                                readonly property var w: Ext.num(modelData.d.when)
                                visible: w !== null
                                x: strip.xOf(w || 0) - 3; y: 21; width: 7; height: 7
                                color: cv.stateColor(Promo.stateOf(modelData, cv.now)); border.width: 0
                                ToolTip.visible: tm.containsMouse; ToolTip.text: Fq.fmtDate(new Date(w || 0), "ddd d MMM") + " · " + (modelData.d.channel || "") + " · " + (modelData.d.text || "")
                                MouseArea { id: tm; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true }
                            }
                        }
                        Rectangle { x: strip.xOf(cv.show) - 1; y: 12; width: 2; height: 25; color: Fq.lime }
                        MText { x: Math.min(strip.width - width, strip.xOf(cv.show) - width / 2); y: 40; text: Fq.t("show"); caps: true; color: Fq.lime }
                        MText { x: 0; y: 0; text: Fq.fmtDate(new Date(strip.t0), "d MMM"); color: Fq.faint }
                        MText { visible: cv.now > strip.t0 && cv.now < strip.t1; x: Math.max(40, strip.xOf(cv.now) - width / 2); y: 0; text: Fq.t("today"); caps: true; color: Fq.text }
                    }

                    // no campaign yet: one button builds it
                    Rectangle {
                        visible: cv.posts.length === 0
                        Layout.fillWidth: true; Layout.topMargin: Fq.s5; implicitHeight: emptyCol.implicitHeight + Fq.s5 * 2
                        color: "transparent"; border.width: 1; border.color: Fq.rule
                        ColumnLayout {
                            id: emptyCol; x: Fq.s5; y: Fq.s5; width: parent.width - Fq.s5 * 2; spacing: Fq.s3
                            DText { text: Fq.t("NO CAMPAIGN YET"); size: 28 }
                            Flow { visible: cv.artistSide; Layout.fillWidth: true; spacing: 6
                                MText { text: Fq.t("This event is"); color: Fq.faint; height: 28; verticalAlignment: Text.AlignVCenter }
                                Chip { objectName: "kind_release"; text: Fq.t("My release"); on: cv.kind === "release"; onClicked: cv.kind = "release" }
                                Chip { text: Fq.t("A show I play"); on: cv.kind === "gig"; onClicked: cv.kind = "gig" }
                                Chip { text: Fq.t("My tour (first date)"); on: cv.kind === "tour"; onClicked: cv.kind = "tour" } }
                            FText { visible: cv.artistSide; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub
                                text: cv.kind === "release" ? Fq.t("Counted back from release day: the announce at T-28, the first single and the mail to radio, blogs and DJs at T-21, the pre-save link and newsletter at T-14, artwork and tracklist at T-7, a snippet two days before, out now on the day, then thank-yous and sharing plays and reviews.")
                                    : cv.kind === "tour" ? Fq.t("Announce the tour a month before the first date, send the dates to press, a newsletter and a dates story, then for every date a this-week post and a tonight story, and a recap after the last one. The dates are the events after this one in the same calendar, and any with you on the line-up.")
                                    : Fq.t("Your side of someone else's night: say you're playing two weeks before, share the promoter's post, a tomorrow and a tonight story, and a thank-you the day after.") }
                            FText { visible: !cv.artistSide; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub
                                text: Fq.t("Build one and every post gets a date, counted back from the show: listings at T-30, the announce at T-28, posters up, the line-up and newsletter at T-14, one card per artist, tickets and the group chats at T-7, the timetable story the day before, the countdown on the day, and the thank-you after. Change, move or delete any of them.") }
                            RowLayout { spacing: Fq.s2
                                FqButton { objectName: "buildCampaign"; text: cv.app.campaignBusy ? Fq.t("Building…") : Fq.t("Build the campaign"); primary: true
                                    enabled: cv.canEdit && !cv.app.campaignBusy; onClicked: cv.build() }
                                FqButton { text: Fq.t("+ One post"); enabled: cv.canEdit; onClicked: cv.addPost() } }
                            MText { visible: !cv.canEdit; text: Fq.t("You can't edit this event's calendar."); color: Fq.warn }
                        }
                    }

                    RowLayout {
                        visible: cv.posts.length > 0; Layout.fillWidth: true; Layout.topMargin: Fq.s3; spacing: Fq.s3
                        MText { Layout.fillWidth: true; color: Fq.faint
                            text: cv.st.next ? Fq.t("Next: %1, %2", [Fq.fmtDateTime(new Date(cv.st.next.d.when), "ddd d MMM hh:mm"), cv.st.next.d.text || ""]) : (cv.st.done === cv.st.total ? Fq.t("Everything's out.") : "") }
                        Link { visible: cv.canEdit; text: Fq.t("+ post"); onClicked: cv.addPost() }
                        Link { visible: cv.canEdit; text: Fq.t("add missing stages"); tone: Fq.sub; onClicked: cv.build() }
                    }

                    Repeater {
                        model: cv.phases
                        delegate: ColumnLayout {
                            id: ph
                            required property var modelData
                            Layout.fillWidth: true; spacing: 0
                            Sec { label: Fq.t(ph.modelData.l) + "  ·  " + ph.modelData.posts.filter(function (p) { return p.d.done === true }).length + "/" + ph.modelData.posts.length }
                            Repeater {
                                model: ph.modelData.posts
                                delegate: PostRow { required property var modelData; view: cv; n: cv.night; p: modelData; Layout.fillWidth: true }
                            }
                        }
                    }
                }
            }
        }
    }

    ItemPopup { id: itemPopup; app: cv.app }
}
