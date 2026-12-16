// Reports for a Lisbon collective (ADR 0020): one question per tab, numbers with a clear owner.
//   Year     — where the money came from and went, how full the nights were, month by month
//   Events   — each event, newest first
//   Artists  — who was on the bills, who got paid; self-description only counted, from the pool
//   Venues   — how often, how full, how it went, per venue
//   Funders  — the numbers DGArtes / Câmara / EGEAC-style reports ask for, a text and a table to copy
//   Lisbon   — the next weekends in the city
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import ".."
import "../popups"
import "../lib/reports.js" as Reports
import "../lib/money.js" as Money
import "../lib/nights.js" as Nights
import "../lib/network.js" as Network
import "../lib/pool.js" as Pool

Rectangle {
    id: rv
    objectName: "reportsView"
    property var app
    color: Fq.ground
    property string mode: "year"             // year | events | artists | venues | funders | city
    property string calId: ""
    property int year: new Date().getFullYear()
    readonly property double now: app.nowTick
    readonly property double from: new Date(year, 0, 1).getTime()
    readonly property double to: new Date(year + 1, 0, 1).getTime()
    readonly property var cal: (calId ? app.calById(calId) : null) || app.freqCals[0] || null
    readonly property var calEvents: cal ? app.expandEvents(app.events.filter(function (e) { return e.calendarId === rv.cal.id }), rv.from, rv.to)
                                              .map(function (o) { var mm = app.eventById(o.seriesId || o.id) || o; var c = {}; for (var k in mm) c[k] = mm[k]; c.startTime = o.startTime; return c }) : []
    // capacities from the Network's venue directory, for events that don't say their own
    readonly property var dirCaps: { var m = {}; Network.list(app.networkAnchor, "venue").forEach(function (v) { if (v.d.capacity) m[String(v.d.name || "").trim().toLowerCase()] = v.d.capacity }); return m }
    function capOf(name) { return rv.dirCaps[String(name || "").trim().toLowerCase()] || 0 }
    readonly property var yr: Reports.yearReport(calEvents, from, to)
    readonly property var ov: Reports.overview(calEvents, from, to, capOf)
    readonly property var ar: Reports.artists(calEvents, from, to, app.networkAnchor ? Pool.entries(app.networkAnchor, {}, "") : [])
    readonly property var vn: Reports.venueRows(calEvents, from, to, capOf)
    readonly property var past: app.freqNights.filter(function (e) { return e.startTime < rv.now && e.startTime > rv.now - 365 * 86400000 })
                                              .sort(function (a, b) { return b.startTime - a.startTime }).slice(0, 30)
    readonly property var pulse: Reports.cityPulse((app.communityCal ? app.events.filter(function (e) { return e.calendarId === app.communityCal.id }) : app.freqNights).concat(app.listingEvents), now, 8)
    function m(n) { return Money.money(n, rv.ov.cur) }
    function pc(x) { return x === null || x === undefined ? "—" : Math.round(x * 100) + "%" }
    readonly property var months: ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

    // one big number with its label
    component Tile: Rectangle {
        property string n: ""
        property string l: ""
        Layout.fillWidth: true; Layout.preferredHeight: 84; color: Fq.mantle; border.width: Fq.bw; border.color: Fq.line
        Column { x: 16; anchors.verticalCenter: parent.verticalCenter; spacing: -2
            DText { text: parent.parent.n; size: 34 }
            FText { text: parent.parent.l; color: Fq.sub; font.pixelSize: 12 } }
    }
    // a labelled amount with a thin bar (one series, one hue)
    component AmountRow: RowLayout {
        property string l: ""
        property string v: ""
        property real share: 0
        property color tone: Fq.lime
        Layout.fillWidth: true; spacing: 10
        FText { Layout.preferredWidth: 190; elide: Text.ElideRight; font.pixelSize: 13; text: parent.l }
        Item { Layout.fillWidth: true; Layout.preferredHeight: 10
            Rectangle { width: Math.max(3, parent.width * parent.parent.share); height: parent.height; radius: 2; color: parent.parent.tone } }
        FText { Layout.preferredWidth: 110; horizontalAlignment: Text.AlignRight; font.pixelSize: 13; font.bold: true; text: parent.v }
    }
    // label … value
    component Fact: RowLayout {
        property string l: ""
        property string v: ""
        Layout.fillWidth: true
        FText { Layout.fillWidth: true; font.pixelSize: 13; wrapMode: Text.Wrap; text: parent.l }
        FText { font.pixelSize: 13; font.bold: true; text: parent.v }
    }

    Flickable {
        anchors.fill: parent; anchors.margins: 20
        clip: true; contentWidth: width; contentHeight: col.implicitHeight + 40
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}
        ColumnLayout {
            id: col
            width: Math.min(parent.width - 12, 1080); x: (parent.width - width) / 2; spacing: 14   // a readable width, centred
            RowLayout {
                Layout.fillWidth: true; spacing: 10
                DText { text: Fq.t("REPORTS"); size: 40; color: Fq.text }
                Item { Layout.fillWidth: true }
                Repeater { model: [{ k: "year", l: "Year" }, { k: "events", l: "Events" }, { k: "artists", l: "Artists" }, { k: "venues", l: "Venues" }, { k: "funders", l: "For funders" }, { k: "city", l: "Lisbon" }]
                    delegate: Chip { required property var modelData; objectName: "rep_" + modelData.k; text: Fq.t(modelData.l); on: rv.mode === modelData.k; onClicked: rv.mode = modelData.k } }
            }
            // which collective, which year (not for the event list or the city)
            Flow { visible: rv.mode !== "events" && rv.mode !== "city"; Layout.fillWidth: true; spacing: 6
                Repeater { model: rv.app.freqCals
                    delegate: Chip { required property var modelData; text: modelData.name || "—"; accent: Fq.acid; on: rv.cal && rv.cal.id === modelData.id; onClicked: rv.calId = modelData.id } }
                Item { width: 12; height: 1 }
                Repeater { model: [new Date().getFullYear() - 1, new Date().getFullYear()]
                    delegate: Chip { required property var modelData; text: String(modelData); accent: Fq.acid; on: rv.year === modelData; onClicked: rv.year = modelData } } }
            FText { visible: rv.mode !== "events" && rv.mode !== "city"; Layout.fillWidth: true; color: Fq.faint; font.pixelSize: 12
                text: Fq.t("Counting: %1 · %2 · confirmed and on-hold events (cancelled ones apart).", [rv.cal ? rv.cal.name : "—", rv.year]) }

            // ── the year: money and audience ──
            ColumnLayout {
                visible: rv.mode === "year"; Layout.fillWidth: true; spacing: 10
                GridLayout {
                    Layout.fillWidth: true; columns: Math.max(2, Math.min(4, Math.floor(col.width / 230))); columnSpacing: -1; rowSpacing: -1
                    Tile { n: String(rv.ov.events); l: Fq.t("events") }
                    Tile { n: String(rv.ov.audience); l: Fq.t("people through the door") }
                    Tile { n: rv.pc(rv.ov.fill); l: Fq.t("average fill (people ÷ capacity)") }
                    Tile { n: rv.m(rv.ov.profit); l: Fq.t("result (income − costs)") }
                }
                GridLayout {
                    Layout.fillWidth: true; columns: col.width > 760 ? 2 : 1; columnSpacing: 32; rowSpacing: 6
                    ColumnLayout { Layout.fillWidth: true; Layout.alignment: Qt.AlignTop; spacing: 6
                        Sec { label: Fq.t("Money in") + " · " + rv.m(rv.ov.income) }
                        FText { visible: rv.ov.incomeRows.length === 0; color: Fq.sub; font.pixelSize: 13; text: Fq.t("No income written down yet: add it in each event's budget.") }
                        Repeater { model: rv.ov.incomeRows
                            delegate: AmountRow { required property var modelData; l: Fq.t(modelData.k); v: rv.m(modelData.v); share: rv.ov.income > 0 ? modelData.v / rv.ov.income : 0; tone: Fq.lime } } }
                    ColumnLayout { Layout.fillWidth: true; Layout.alignment: Qt.AlignTop; spacing: 6
                        Sec { label: Fq.t("Money out") + " · " + rv.m(rv.ov.costs) }
                        FText { visible: rv.ov.costRows.length === 0; color: Fq.sub; font.pixelSize: 13; text: Fq.t("No costs written down yet.") }
                        Repeater { model: rv.ov.costRows
                            delegate: AmountRow { required property var modelData; l: Fq.t(modelData.k); v: rv.m(modelData.v); share: rv.ov.costs > 0 ? modelData.v / rv.ov.costs : 0; tone: Fq.pink } } }
                }
                FText { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.faint; font.pixelSize: 11
                    text: Fq.t("Budget lines are sorted by the words in them (\"apoio\", \"bar\", \"sala\", \"som\", \"cartaz\"…); anything else is Other.") }
                Sec { label: Fq.t("How it went") }
                GridLayout { Layout.fillWidth: true; columns: col.width > 760 ? 2 : 1; columnSpacing: 32; rowSpacing: 4
                    Fact { l: Fq.t("Events that covered their costs"); v: rv.ov.withMoney ? rv.ov.brokeEven + " / " + rv.ov.withMoney : "—" }
                    Fact { l: Fq.t("Cost per person"); v: rv.ov.costPerHead === null ? "—" : rv.m(rv.ov.costPerHead) }
                    Fact { l: Fq.t("Average paid ticket"); v: rv.ov.avgTicket === null ? "—" : rv.m(rv.ov.avgTicket) }
                    Fact { l: Fq.t("Share of income from grants and support"); v: rv.pc(rv.ov.grantShare) } }
                Sec { label: Fq.t("Month by month (people)") }
                Row {
                    id: mrow
                    readonly property int maxA: Math.max.apply(null, rv.ov.months.map(function (x) { return x.audience }).concat([1]))
                    Layout.fillWidth: true; Layout.preferredHeight: 110; spacing: 4
                    Repeater { model: rv.ov.months
                        delegate: Item { required property var modelData; required property int index
                            width: (mrow.width - 11 * 4) / 12; height: mrow.height
                            Rectangle { anchors.bottom: ml.top; anchors.bottomMargin: 4; width: parent.width; radius: 2
                                height: modelData.audience > 0 ? Math.max(3, (parent.height - 40) * modelData.audience / mrow.maxA) : 1
                                color: modelData.audience > 0 ? Fq.lime : Fq.line }
                            FText { anchors.bottom: ml.top; anchors.bottomMargin: (modelData.audience > 0 ? Math.max(3, (parent.height - 40) * modelData.audience / mrow.maxA) : 1) + 6
                                anchors.horizontalCenter: parent.horizontalCenter; visible: modelData.audience > 0 && mMA.containsMouse; font.pixelSize: 11; text: String(modelData.audience) }
                            FText { id: ml; anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter; font.pixelSize: 11; color: Fq.sub
                                text: Fq.fmtDate(new Date(rv.year, index, 1), "MMM") }
                            MouseArea { id: mMA; anchors.fill: parent; hoverEnabled: true
                                ToolTip.visible: containsMouse; ToolTip.text: Fq.t("%1 events · %2 people", [modelData.events, modelData.audience]) } } } }
            }

            // ── events, one by one ──
            ColumnLayout {
                visible: rv.mode === "events"; Layout.fillWidth: true; spacing: 6
                FText { Layout.fillWidth: true; color: Fq.sub; font.pixelSize: 13; text: Fq.t("The last year's events, newest first. Tap one to open it.") }
                FText { visible: rv.past.length === 0; color: Fq.sub; font.pixelSize: 13; text: Fq.t("No past events yet.") }
                Repeater {
                    model: rv.past.length
                    delegate: Rectangle {
                        id: er
                        required property int index
                        readonly property var e: rv.past[index]
                        readonly property var r: Reports.eventResult(e)
                        Layout.fillWidth: true; Layout.preferredHeight: erc.implicitHeight + 14
                        color: erMA.containsMouse ? Fq.surface : Fq.mantle; border.width: Fq.bw; border.color: Fq.line
                        MouseArea { id: erMA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: rv.app.openOccurrence(er.e) }
                        RowLayout {
                            id: erc
                            x: 14; y: 7; width: parent.width - 28; spacing: 14
                            DText { text: Fq.fmtDate(new Date(er.e.startTime), "dd.MM"); size: 26 }
                            FText { Layout.fillWidth: true; elide: Text.ElideRight; font.pixelSize: 14; textFormat: Text.PlainText; text: er.e.title || "" }
                            FText { font.pixelSize: 13; color: Fq.sub; text: er.r.attendance ? Fq.t("%1 people", [er.r.attendance]) + (er.r.fill !== null ? " · " + rv.pc(er.r.fill) : "") : "" }
                            FText { font.pixelSize: 13; color: Fq.sub; text: er.r.artists ? Fq.t("%1 artists", [er.r.artists]) : "" }
                            FText { Layout.preferredWidth: 110; horizontalAlignment: Text.AlignRight; font.pixelSize: 13; font.bold: true; color: er.r.profit < 0 ? Fq.red : Fq.lime; text: er.r.hasMoney ? Money.money(er.r.profit, er.r.cur) : "—" }
                        }
                    }
                }
            }

            // ── artists ──
            ColumnLayout {
                visible: rv.mode === "artists"; Layout.fillWidth: true; spacing: 10
                GridLayout {
                    Layout.fillWidth: true; columns: Math.max(2, Math.min(4, Math.floor(col.width / 230))); columnSpacing: -1; rowSpacing: -1
                    Tile { n: String(rv.ar.artists); l: Fq.t("different artists") }
                    Tile { n: rv.ar.bookings ? rv.pc(rv.ar.paid / rv.ar.bookings) : "—"; l: Fq.t("of bookings paid a fee") }
                    Tile { n: rv.ar.avgFee === null ? "—" : Money.money(rv.ar.avgFee, rv.ar.cur); l: Fq.t("average fee") }
                    Tile { n: Money.money(rv.ar.fees, rv.ar.cur); l: Fq.t("paid to artists") }
                }
                FText { visible: rv.ar.unpaid > 0; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.warn; font.pixelSize: 13
                    text: Fq.t("%1 bookings have no fee written down. Unpaid, or just not filled in?", [rv.ar.unpaid]) }
                Sec { label: Fq.t("From the booking tick-boxes") }
                GridLayout { Layout.fillWidth: true; columns: col.width > 760 ? 2 : 1; columnSpacing: 32; rowSpacing: 4
                    Fact { l: Fq.t("Lisbon-based artists"); v: rv.ar.local + " (" + rv.pc(rv.ar.artists ? rv.ar.local / rv.ar.artists : null) + ")" }
                    Fact { l: Fq.t("Women and non-binary artists"); v: rv.ar.wnb + " (" + rv.pc(rv.ar.artists ? rv.ar.wnb / rv.ar.artists : null) + ")" }
                    Fact { l: Fq.t("First-time performers"); v: rv.ar.first + " (" + rv.pc(rv.ar.artists ? rv.ar.first / rv.ar.artists : null) + ")" }
                    Fact { l: Fq.t("Emerging (2 years or less)"); v: rv.ar.emerging + " (" + rv.pc(rv.ar.artists ? rv.ar.emerging / rv.ar.artists : null) + ")" }
                    Fact { l: Fq.t("Veteran (10 years or more)"); v: rv.ar.veteran + " (" + rv.pc(rv.ar.artists ? rv.ar.veteran / rv.ar.artists : null) + ")" }
                    Fact { l: Fq.t("Booked 3 times or more"); v: String(rv.ar.repeat) } }
                FText { visible: rv.ar.top.length > 0; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub; font.pixelSize: 12; textFormat: Text.PlainText
                    text: Fq.t("Most booked: %1. Room for someone new?", [rv.ar.top.map(function (x) { return x.name + " (" + x.n + ")" }).join(", ")]) }
                Sec { label: Fq.t("How they describe themselves (artist pool)") }
                FText { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub; font.pixelSize: 12
                    text: Fq.t("Only what artists chose to share in the artist pool, matched by name, and only ever counted. Fewer than 3 shows as “fewer than 3”, so nobody can be picked out. %1 of %2 artists are in the pool.", [rv.ar.inPool, rv.ar.artists]) }
                FText { visible: rv.ar.groupRows.length === 0; color: Fq.sub; font.pixelSize: 13; text: Fq.t("Nothing to count yet.") }
                Repeater { model: rv.ar.groupRows
                    delegate: Fact { required property var modelData; l: Fq.t(modelData.k); v: Reports.safeCount(modelData.n, Fq.t) } }
            }

            // ── venues ──
            ColumnLayout {
                visible: rv.mode === "venues"; Layout.fillWidth: true; spacing: 6
                FText { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub; font.pixelSize: 13
                    text: Fq.t("Where you played and how it went: handy when you negotiate the next deal. Capacity comes from the event's tickets, or from the venue directory.") }
                FText { visible: rv.vn.length === 0; color: Fq.sub; font.pixelSize: 13; text: Fq.t("No venues on this year's events yet.") }
                RowLayout { visible: rv.vn.length > 0; Layout.fillWidth: true; spacing: 14
                    MText { Layout.fillWidth: true; text: Fq.t("Venue"); caps: true; color: Fq.faint }
                    MText { Layout.preferredWidth: 70; horizontalAlignment: Text.AlignRight; text: Fq.t("Events"); caps: true; color: Fq.faint }
                    MText { Layout.preferredWidth: 110; horizontalAlignment: Text.AlignRight; text: Fq.t("People / night"); caps: true; color: Fq.faint }
                    MText { Layout.preferredWidth: 70; horizontalAlignment: Text.AlignRight; text: Fq.t("Fill"); caps: true; color: Fq.faint }
                    MText { Layout.preferredWidth: 120; horizontalAlignment: Text.AlignRight; text: Fq.t("Result"); caps: true; color: Fq.faint } }
                Repeater { model: rv.vn
                    delegate: Rectangle { required property var modelData
                        Layout.fillWidth: true; Layout.preferredHeight: 38; color: Fq.mantle; border.width: Fq.bw; border.color: Fq.line
                        RowLayout { x: 14; width: parent.width - 28; anchors.verticalCenter: parent.verticalCenter; spacing: 14
                            FText { Layout.fillWidth: true; elide: Text.ElideRight; font.pixelSize: 14; textFormat: Text.PlainText; text: modelData.name }
                            FText { Layout.preferredWidth: 70; horizontalAlignment: Text.AlignRight; font.pixelSize: 13; text: String(modelData.events) }
                            FText { Layout.preferredWidth: 110; horizontalAlignment: Text.AlignRight; font.pixelSize: 13; text: modelData.avgAudience ? String(modelData.avgAudience) : "—" }
                            FText { Layout.preferredWidth: 70; horizontalAlignment: Text.AlignRight; font.pixelSize: 13; text: rv.pc(modelData.fill) }
                            FText { Layout.preferredWidth: 120; horizontalAlignment: Text.AlignRight; font.pixelSize: 13; font.bold: true; color: modelData.result < 0 ? Fq.red : Fq.lime; text: Money.money(modelData.result, modelData.cur) } } } }
            }

            // ── for funders ──
            ColumnLayout {
                visible: rv.mode === "funders"; Layout.fillWidth: true; spacing: 10
                FText { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub; font.pixelSize: 13
                    text: Fq.t("What activity reports usually ask for (DGArtes, Câmara Municipal de Lisboa, EGEAC, Juntas de Freguesia): how many sessions, how many people, who was programmed, what was free and accessible. Copy the text into the form, and the table into a spreadsheet for the list of activities.") }
                GridLayout { Layout.fillWidth: true; columns: col.width > 760 ? 2 : 1; columnSpacing: 32; rowSpacing: 4
                    Fact { l: Fq.t("Sessions"); v: String(rv.yr.events) }
                    Fact { l: Fq.t("Audience"); v: rv.yr.audience + " (" + Fq.t("%1 on average", [rv.yr.avgAudience]) + ")" }
                    Fact { l: Fq.t("Artists"); v: String(rv.yr.artists) }
                    Fact { l: Fq.t("Artist fees paid"); v: String(rv.yr.paidArtists) }
                    Fact { l: Fq.t("Lisbon-based artists"); v: String(rv.yr.local) }
                    Fact { l: Fq.t("Women and non-binary artists"); v: String(rv.yr.wnb) }
                    Fact { l: Fq.t("First-time performers"); v: String(rv.yr.first) }
                    Fact { l: Fq.t("Emerging artists (2 years or less)"); v: String(rv.yr.emerging) }
                    Fact { l: Fq.t("Veteran artists (10 years or more)"); v: String(rv.yr.veteran) }
                    Fact { l: Fq.t("Free events"); v: String(rv.yr.free) }
                    Fact { l: Fq.t("Events with accessibility measures"); v: String(rv.yr.accessible) }
                    Fact { l: Fq.t("Venues"); v: String(rv.yr.venues) }
                    Fact { l: Fq.t("Crew"); v: String(rv.yr.crew) }
                    Fact { l: Fq.t("Income from grants and support"); v: rv.m(rv.ov.inBy["Grants and support"] || 0) } }
                FText { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.faint; font.pixelSize: 11
                    text: Fq.t("Artist numbers come from the optional tick-boxes in each booking (Lisbon-based, woman or non-binary, first time on stage, emerging, veteran).") }
                RowLayout { spacing: 10
                    FqButton { primary: true; text: Fq.t("Copy for an application")
                        onClicked: rv.app.copyText(Reports.applicationText(rv.yr, rv.cal ? rv.cal.name : "", String(rv.year), Fq.t), Fq.t("Text copied: paste it into the application.")) }
                    FqButton { objectName: "copyCsv"; text: Fq.t("Copy the list of activities (table)")
                        onClicked: rv.app.copyText(Reports.activityCsv(rv.calEvents, rv.from, rv.to, Fq.t), Fq.t("Table copied: paste it into a spreadsheet.")) }
                    Link { text: Fq.t("open the funding library →"); onClicked: rv.app.section = "resources" } }
            }

            // ── the city ──
            ColumnLayout {
                visible: rv.mode === "city"; Layout.fillWidth: true; spacing: 8
                FText { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub; font.pixelSize: 13
                    text: Fq.t("The next eight weekends in Lisbon, from the Lisboa calendar and public listings. Pick a quiet one, avoid the crowded nights.") }
                Repeater {
                    model: rv.pulse.weekends
                    delegate: RowLayout {
                        required property var modelData
                        Layout.fillWidth: true; spacing: 12
                        FText { Layout.preferredWidth: 120; font.pixelSize: 13; text: Fq.fmtDate(new Date(modelData.start), "d MMM") + " – " + Fq.fmtDate(new Date(modelData.end - 1), "d MMM") }
                        Rectangle { Layout.preferredWidth: Math.max(4, (col.width - 420) * modelData.count / rv.pulse.max); Layout.preferredHeight: 14
                            color: modelData.count === 0 ? Fq.line : modelData.count >= rv.pulse.max * 0.8 ? Fq.pink : Fq.lime }
                        FText { Layout.fillWidth: true; elide: Text.ElideRight; color: Fq.sub; font.pixelSize: 12
                            text: modelData.count ? Fq.t("%1 events", [modelData.count]) + " · " + modelData.titles.join(", ") : Fq.t("nothing announced yet") }
                    }
                }
                FText { visible: rv.pulse.crowded.length > 0; Layout.topMargin: 6; color: Fq.warn; font.pixelSize: 13
                    text: Fq.t("Crowded nights (3+ events): %1", [rv.pulse.crowded.map(function (c) { return Fq.fmtDate(new Date(c.day), "ddd d MMM") + " (" + c.n + ")" }).join(", ")]) }
            }
        }
    }
}
