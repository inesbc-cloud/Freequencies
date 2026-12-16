// Promo → Artist kit (ADR 0024): what an artist needs beside the promo images.
//   EPK             — a one-sheet for promoters (text to paste, or a PNG), started from your Artist pool entry.
//   My month        — each day: a show (with the fee), free (with the fee you ask) or busy; what's confirmed
//                     and what's still being talked about; the free days become the Bookings open image.
//   Recibos verdes  — one reminder per paid show, with the IRS withholding and what you get.
// Shows come from events with you on the line-up (fee and status from the booking) plus shows you
// add here. All of it stays on this computer (Settings): nothing is shared unless you copy or save it.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import QtCore
import ".."
import "../.."
import "../lib/artist.js" as Artist
import "../lib/money.js" as Money
import "../lib/network.js" as Network

Rectangle {
    id: kv
    objectName: "artistKitView"
    property var app
    color: Fq.ground
    signal makeFreeDates(var lines)

    property string tab: "month"            // epk | month | rv
    readonly property double now: app.nowTick
    Settings { id: store; category: "freequencies-artist-kit"
        property string epk: "{}"; property string gigs: "[]"; property string marks: "{}"; property string rvDone: "{}"; property string wht: "23"; property string photo: "" }
    function parse(s, d) { try { var v = JSON.parse(s); return v === null || v === undefined ? d : v } catch (e) { return d } }
    property var epk: ({})
    property var ownGigs: []
    property var marks: ({})
    property var rvDone: ({})
    Component.onCompleted: { epk = parse(store.epk, {}); ownGigs = parse(store.gigs, []); marks = parse(store.marks, {}); rvDone = parse(store.rvDone, {}) }

    // your own Artist pool entry fills what the EPK doesn't have yet
    readonly property var poolEntry: {
        var a = app.networkAnchor; if (!a) return null
        var me = app.meOn(a); if (!me) return null
        var xs = Network.list(a, "pool").filter(function (x) { return x.author === me })
        return xs.length ? xs[0].d : null
    }
    readonly property var epkFull: { var e = Artist.epkFromPool(epk, poolEntry); if (!e.name) e.name = app.artistName; return e }
    function setEpk(k, v) { var o = {}; for (var x in kv.epk) o[x] = kv.epk[x]; o[k] = v; kv.epk = o; store.epk = JSON.stringify(o) }

    readonly property var allGigs: app.myBookings(0).concat(ownGigs.map(function (g) { var o = {}; for (var k in g) o[k] = g[k]; o.own = true; return o }))
    function saveGigs(xs) { kv.ownGigs = xs; store.gigs = JSON.stringify(xs) }
    function addGig(g) { saveGigs(kv.ownGigs.concat([g])) }
    function removeGig(id) { saveGigs(kv.ownGigs.filter(function (g) { return g.id !== id })) }
    function mark(key, s, fee) { kv.marks = Artist.setMark(kv.marks, key, s, fee); store.marks = JSON.stringify(kv.marks) }

    property int year: new Date().getFullYear()
    property int mon: new Date().getMonth()
    function shift(d) { var t = new Date(kv.year, kv.mon + d, 1); kv.year = t.getFullYear(); kv.mon = t.getMonth(); kv.pick = "" }
    readonly property var m: Artist.month(year, mon, allGigs, marks, now)
    property string pick: ""                 // the day being edited, "2027-01-16"
    readonly property var pickDay: { for (var i = 0; i < m.days.length; i++) if (m.days[i].key === pick) return m.days[i]; return null }

    readonly property var rv: Artist.receipts(allGigs, rvDone, now, store.wht)
    readonly property int rvTodo: Artist.todoCount(rv)
    function toggleRv(key) { var o = {}; for (var k in kv.rvDone) o[k] = kv.rvDone[k]; if (o[key]) delete o[key]; else o[key] = true; kv.rvDone = o; store.rvDone = JSON.stringify(o) }
    function eur(v, cur) { return Money.money(v, cur || "EUR") }

    RowLayout {
        anchors.fill: parent; spacing: 0

        // ── left: you, and the three parts ──
        Rectangle {
            Layout.preferredWidth: 280; Layout.fillHeight: true; color: Fq.mantle
            Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Fq.line }
            ColumnLayout {
                anchors.fill: parent; anchors.margins: Fq.s4; spacing: Fq.s1
                DText { text: Fq.t("ARTIST KIT"); size: 34; color: Fq.text; Layout.bottomMargin: Fq.s2 }
                Label_ { text: Fq.t("Artist name") }
                Field { objectName: "kitArtistName"; Layout.fillWidth: true; text: kv.app.artistName; placeholderText: Fq.t("e.g. DJ Um"); onEditingFinished: kv.app.setArtistName(text.trim()) }
                Item { implicitHeight: Fq.s3 }
                Repeater {
                    model: [{ k: "month", l: Fq.t("My month"), sub: kv.m.shows ? Fq.t("%1 shows · %2 free days", [kv.m.shows, kv.m.free]) : Fq.t("dates, free days, fees") },
                            { k: "rv", l: Fq.t("Recibos verdes"), sub: kv.rvTodo ? Fq.t("%1 to issue", [kv.rvTodo]) : Fq.t("all issued") },
                            { k: "epk", l: Fq.t("EPK"), sub: Artist.epkMissing(kv.epkFull).length ? Fq.t("%1 things missing", [Artist.epkMissing(kv.epkFull).length]) : Fq.t("ready to send") }]
                    delegate: Rectangle {
                        required property var modelData
                        objectName: "kitTab_" + modelData.k
                        Layout.fillWidth: true; implicitHeight: 52
                        color: kv.tab === modelData.k || tm.containsMouse ? Fq.surface : "transparent"
                        Rectangle { visible: kv.tab === modelData.k; width: 2; height: parent.height; color: Fq.lime }
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Fq.line }
                        Column { x: Fq.s3; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                            FText { text: modelData.l; font.weight: Font.Medium }
                            MText { text: modelData.sub; color: modelData.k === "rv" && kv.rvTodo ? Fq.warn : Fq.faint } }
                        MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: kv.tab = modelData.k }
                    }
                }
                Item { Layout.fillHeight: true }
                MText { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.faint
                    text: Fq.t("Kept on this computer only. Shows with you on the line-up come in by themselves, with the fee from the booking.") }
            }
        }

        Flickable {
            Layout.fillWidth: true; Layout.fillHeight: true; clip: true
            contentWidth: width; contentHeight: main.implicitHeight + Fq.s6
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {}
            ColumnLayout {
                id: main
                width: Math.min(parent.width - Fq.s6 * 2, 1000); x: Fq.s6; y: Fq.s5; spacing: Fq.s2

                // ══ MY MONTH ══
                ColumnLayout {
                    visible: kv.tab === "month"; Layout.fillWidth: true; spacing: Fq.s2
                    RowLayout { Layout.fillWidth: true; spacing: Fq.s3
                        Link { text: "‹"; font.pixelSize: 28; onClicked: kv.shift(-1) }
                        DText { text: Fq.fmtDate(new Date(kv.m.first), "MMMM yyyy").toUpperCase(); size: 44 }
                        Link { text: "›"; font.pixelSize: 28; onClicked: kv.shift(1) }
                        Item { Layout.fillWidth: true }
                        ColumnLayout { spacing: 0
                            DText { Layout.alignment: Qt.AlignRight; size: 36; color: Fq.lime; text: kv.eur(kv.m.confirmed) }
                            MText { Layout.alignment: Qt.AlignRight; color: Fq.faint; text: Fq.t("confirmed") + (kv.m.asked ? "  ·  " + Fq.t("%1 being talked about", [kv.eur(kv.m.asked)]) : "") } }
                    }
                    MText { Layout.fillWidth: true; color: Fq.sub
                        text: Fq.t("%1 shows · %2 free days ahead. Click a day to mark it free (with the fee you ask) or busy, or to add a show.", [kv.m.shows, kv.m.free]) }

                    GridLayout {
                        id: grid
                        Layout.fillWidth: true; columns: 7; columnSpacing: 4; rowSpacing: 4
                        Repeater { model: [Fq.t("Mon"), Fq.t("Tue"), Fq.t("Wed"), Fq.t("Thu"), Fq.t("Fri"), Fq.t("Sat"), Fq.t("Sun")]
                            delegate: MText { required property var modelData; Layout.fillWidth: true; text: modelData; caps: true; color: Fq.faint } }
                        Repeater { model: kv.m.lead; delegate: Item { Layout.fillWidth: true; implicitHeight: 1 } }
                        Repeater {
                            model: kv.m.days
                            delegate: Rectangle {
                                id: dc
                                required property var modelData
                                Layout.fillWidth: true; Layout.preferredWidth: 100; implicitHeight: 84
                                opacity: modelData.past ? 0.55 : 1
                                color: modelData.mark === "show" ? Qt.rgba(Fq.lime.r, Fq.lime.g, Fq.lime.b, 0.16) : modelData.mark === "free" ? Fq.surface : modelData.mark === "busy" ? Fq.mantle : "transparent"
                                border.width: kv.pick === modelData.key ? 2 : 1
                                border.color: kv.pick === modelData.key ? Fq.lime : modelData.mark === "free" ? Fq.lime : Fq.line
                                ColumnLayout {
                                    x: 6; y: 4; width: parent.width - 12; spacing: 1
                                    FText { text: dc.modelData.d; font.weight: Font.Medium; color: dc.modelData.mark === "busy" ? Fq.faint : Fq.text }
                                    Repeater { model: dc.modelData.gigs.slice(0, 2)
                                        delegate: MText { required property var modelData; Layout.fillWidth: true; elide: Text.ElideRight
                                            text: (modelData.fee !== null ? kv.eur(modelData.fee, modelData.currency) + " " : "") + modelData.title
                                            color: modelData.status === "confirmed" ? Fq.text : Fq.warn } }
                                    MText { visible: dc.modelData.mark === "free"; text: Fq.t("free") + (dc.modelData.fee ? " · " + dc.modelData.fee : ""); color: Fq.lime; caps: true }
                                    MText { visible: dc.modelData.mark === "busy"; text: Fq.t("busy"); color: Fq.faint; caps: true }
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: kv.pick = kv.pick === dc.modelData.key ? "" : dc.modelData.key }
                            }
                        }
                    }
                    RowLayout { spacing: Fq.s3
                        MText { text: "■ " + Fq.t("confirmed"); color: Fq.text } MText { text: "■ " + Fq.t("being talked about"); color: Fq.warn }
                        MText { text: "■ " + Fq.t("free"); color: Fq.lime } MText { text: "■ " + Fq.t("busy"); color: Fq.faint } }

                    // the picked day
                    Rectangle {
                        visible: !!kv.pickDay
                        Layout.fillWidth: true; implicitHeight: dayCol.implicitHeight + Fq.s4 * 2; color: "transparent"; border.width: 1; border.color: Fq.rule
                        ColumnLayout {
                            id: dayCol; x: Fq.s4; y: Fq.s4; width: parent.width - Fq.s4 * 2; spacing: Fq.s2
                            DText { text: kv.pickDay ? Fq.fmtDate(new Date(Artist.keyTime(kv.pickDay.key)), "dddd d MMMM").toUpperCase() : ""; size: 26 }
                            Repeater { model: kv.pickDay ? kv.pickDay.gigs : []
                                delegate: RowLayout { required property var modelData; Layout.fillWidth: true; spacing: Fq.s2
                                    Badge { text: modelData.status === "confirmed" ? Fq.t("Confirmed") : Fq.t("Being talked about"); tone: modelData.status === "confirmed" ? Fq.lime : Fq.warn }
                                    FText { Layout.fillWidth: true; elide: Text.ElideRight; text: [modelData.title, modelData.venue].filter(function (x) { return !!x }).join(" · ") }
                                    FText { text: modelData.fee !== null ? kv.eur(modelData.fee, modelData.currency) : Fq.t("no fee yet"); color: Fq.sub }
                                    Link { visible: !!modelData.own; text: Fq.t("remove"); tone: Fq.red; onClicked: kv.removeGig(modelData.id) }
                                    MText { visible: !modelData.own; text: Fq.t("from the event"); color: Fq.faint } } }
                            RowLayout { visible: !!kv.pickDay && !kv.pickDay.gigs.length; spacing: Fq.s2
                                Chip { objectName: "markFree"; text: Fq.t("Free"); on: !!kv.pickDay && kv.pickDay.mark === "free"; onClicked: kv.mark(kv.pick, "free", askFee.text) }
                                Field { id: askFee; Layout.preferredWidth: 170; placeholderText: Fq.t("fee you ask, e.g. 300€"); text: kv.pickDay ? kv.pickDay.fee : ""
                                    onEditingFinished: if (kv.pickDay && kv.pickDay.mark === "free") kv.mark(kv.pick, "free", text) }
                                Chip { text: Fq.t("Busy"); on: !!kv.pickDay && kv.pickDay.mark === "busy"; onClicked: kv.mark(kv.pick, "busy") }
                                Link { visible: !!kv.pickDay && kv.pickDay.mark !== ""; text: Fq.t("clear"); tone: Fq.sub; onClicked: kv.mark(kv.pick, "") } }
                            Label_ { text: Fq.t("Add a show on this day") }
                            RowLayout { Layout.fillWidth: true; spacing: Fq.s2
                                Field { id: gTitle; objectName: "gigTitle"; Layout.fillWidth: true; placeholderText: Fq.t("Night or festival") }
                                Field { id: gVenue; Layout.preferredWidth: 160; placeholderText: Fq.t("Venue, city") }
                                Field { id: gFee; objectName: "gigFee"; Layout.preferredWidth: 90; placeholderText: Fq.t("Fee €") }
                                Chip { id: gConf; property bool v: true; text: v ? Fq.t("Confirmed") : Fq.t("Being talked about"); on: v; onClicked: v = !v }
                                FqButton { objectName: "addGig"; text: Fq.t("Add"); primary: true; enabled: gTitle.text.trim() !== ""
                                    onClicked: { var t = Artist.keyTime(kv.pick); kv.addGig({ id: "own:" + Date.now(), start: t + 22 * 3600000, title: gTitle.text.trim(), venue: gVenue.text.trim(),
                                                  fee: gFee.text.trim(), currency: "EUR", status: gConf.v ? "confirmed" : "asked" }); kv.mark(kv.pick, ""); gTitle.text = ""; gVenue.text = ""; gFee.text = "" } }
                            }
                        }
                    }
                    RowLayout { Layout.fillWidth: true; Layout.topMargin: Fq.s3; spacing: Fq.s3
                        FqButton { text: Fq.t("Make the Bookings open image"); enabled: Artist.freeLines(kv.m).length > 0; onClicked: kv.makeFreeDates(Artist.freeLines(kv.m)) }
                        FqButton { text: Fq.t("Copy free days"); enabled: Artist.freeLines(kv.m).length > 0
                            onClicked: kv.app.copyText(Artist.freeLines(kv.m).join("\n"), Fq.t("Free days copied")) }
                    }
                }

                // ══ RECIBOS VERDES ══
                ColumnLayout {
                    visible: kv.tab === "rv"; Layout.fillWidth: true; spacing: Fq.s2
                    DText { text: Fq.t("RECIBOS VERDES"); size: 44 }
                    FText { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub
                        text: Fq.t("One per paid show. Issue it on Portal das Finanças (Recibos Verdes → Emitir) when you're paid, within 5 working days. Tick it once it's done. Not tax advice: check with your accountant.") }
                    RowLayout { spacing: Fq.s2
                        MText { text: Fq.t("IRS withheld by the promoter"); color: Fq.faint }
                        Chip { text: "23%"; on: store.wht === "23"; onClicked: store.wht = "23" }
                        Chip { text: Fq.t("25% (based abroad)"); on: store.wht === "25"; onClicked: store.wht = "25" }
                        Chip { text: Fq.t("0% (exempt / no withholding)"); on: store.wht === "0"; onClicked: store.wht = "0" } }
                    FText { visible: !kv.rv.length; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.faint
                        text: Fq.t("Nothing yet. Confirmed shows with a fee show up here the day after.") }
                    Repeater {
                        model: kv.rv
                        delegate: Rectangle {
                            id: rr
                            required property var modelData
                            Layout.fillWidth: true; implicitHeight: rrow.implicitHeight + 20; color: "transparent"
                            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Fq.line }
                            RowLayout {
                                id: rrow; width: parent.width; anchors.verticalCenter: parent.verticalCenter; spacing: Fq.s3
                                Rectangle { implicitWidth: 16; implicitHeight: 16; color: rr.modelData.done ? Fq.lime : "transparent"; border.width: 1; border.color: rr.modelData.done ? Fq.lime : Fq.rule
                                    MText { anchors.centerIn: parent; visible: rr.modelData.done; text: "✓"; color: Fq.ink; font.bold: true }
                                    MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: kv.toggleRv(rr.modelData.key) } }
                                MText { Layout.preferredWidth: 90; text: Fq.fmtDate(new Date(rr.modelData.gig.start), "ddd d MMM"); color: rr.modelData.late ? Fq.red : Fq.sub }
                                ColumnLayout { Layout.fillWidth: true; spacing: 1
                                    FText { Layout.fillWidth: true; elide: Text.ElideRight; text: rr.modelData.gig.title + (rr.modelData.gig.venue ? " · " + rr.modelData.gig.venue : ""); font.strikeout: rr.modelData.done; color: rr.modelData.done ? Fq.faint : Fq.text }
                                    MText { text: rr.modelData.done ? Fq.t("issued") : rr.modelData.late ? Fq.t("late: more than a week since the show") : Fq.t("to issue"); color: rr.modelData.late ? Fq.red : Fq.faint } }
                                ColumnLayout { spacing: 1
                                    FText { Layout.alignment: Qt.AlignRight; text: Fq.t("Recibo: %1", [kv.eur(rr.modelData.calc.gross, rr.modelData.gig.currency)]) }
                                    MText { Layout.alignment: Qt.AlignRight; color: Fq.faint
                                        text: Fq.t("IRS %1%: %2 · you get %3", [rr.modelData.calc.wht, kv.eur(rr.modelData.calc.withheld, rr.modelData.gig.currency), kv.eur(rr.modelData.calc.net, rr.modelData.gig.currency)]) } }
                                FqButton { text: Fq.t("Copy details"); onClicked: kv.app.copyText([rr.modelData.gig.title, Fq.fmtDate(new Date(rr.modelData.gig.start), "dd/MM/yyyy"), rr.modelData.gig.venue,
                                    Fq.t("Recibo: %1", [kv.eur(rr.modelData.calc.gross, rr.modelData.gig.currency)])].filter(function (x) { return !!x }).join("\n"), Fq.t("Copied")) }
                            }
                        }
                    }
                }

                // ══ EPK ══
                RowLayout {
                    visible: kv.tab === "epk"; Layout.fillWidth: true; spacing: Fq.s5
                    ColumnLayout {
                        Layout.fillWidth: true; Layout.alignment: Qt.AlignTop; spacing: Fq.s1
                        DText { text: Fq.t("EPK"); size: 44 }
                        FText { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub
                            text: Fq.t("The one page you send promoters. It starts from your Artist pool entry; what you change here stays on this computer.") }
                        Repeater {
                            model: [{ k: "name", l: "Artist name" }, { k: "pronouns", l: "Pronouns (optional)" }, { k: "based", l: "Based in" }, { k: "genres", l: "Sounds / genres" },
                                    { k: "bio", l: "Short bio (EN)", long: true }, { k: "bioPt", l: "Short bio (PT)", long: true }, { k: "listen", l: "Where to listen (SoundCloud, Bandcamp, a mix)" },
                                    { k: "links", l: "Instagram, RA, website" }, { k: "press", l: "Press quotes or past nights (optional)", long: true },
                                    { k: "rider", l: "Tech rider (e.g. 2× CDJ-3000, DJM-900, booth monitor)", long: true }, { k: "fee", l: "Fee (a range, or 'ask me')" }, { k: "contact", l: "Bookings contact" }]
                            delegate: ColumnLayout {
                                required property var modelData
                                Layout.fillWidth: true; spacing: 4
                                Label_ { text: Fq.t(modelData.l) + (Artist.EPK_NEED.indexOf(modelData.k) >= 0 && !(kv.epkFull[modelData.k] || "").trim() ? "  *" : "") }
                                Field { visible: !modelData.long; Layout.fillWidth: true; text: kv.epkFull[modelData.k] || ""; onTextEdited: kv.setEpk(modelData.k, text) }
                                TextArea { visible: !!modelData.long; Layout.fillWidth: true; Layout.preferredHeight: 76; wrapMode: TextEdit.Wrap; text: kv.epkFull[modelData.k] || ""
                                    color: Fq.text; font.pixelSize: 13; font.family: Fq.body; selectByMouse: true; onTextChanged: if (activeFocus) kv.setEpk(modelData.k, text)
                                    background: Rectangle { color: Fq.mantle; border.width: 1; border.color: parent.activeFocus ? Fq.lime : Fq.rule } }
                            }
                        }
                    }
                    ColumnLayout {
                        Layout.preferredWidth: 420; Layout.alignment: Qt.AlignTop; spacing: Fq.s2
                        Item {
                            Layout.preferredWidth: 420; Layout.preferredHeight: 420 * sheet.height / sheet.width
                            EpkSheet { id: sheet; objectName: "epkSheet"; e: kv.epkFull; photo: store.photo; lang: kv.lang; transformOrigin: Item.TopLeft; scale: 420 / width }
                        }
                        RowLayout { spacing: Fq.s2
                            Chip { text: "EN"; on: kv.lang === "en"; onClicked: kv.lang = "en" }
                            Chip { text: "PT"; on: kv.lang === "pt"; onClicked: kv.lang = "pt" }
                            Link { text: store.photo ? Fq.t("change photo") : Fq.t("add a photo"); onClicked: photoDialog.open() }
                            Link { visible: store.photo !== ""; text: Fq.t("remove"); tone: Fq.red; onClicked: store.photo = "" } }
                        RowLayout { spacing: Fq.s2
                            FqButton { objectName: "copyEpk"; text: Fq.t("Copy as text"); primary: true; onClicked: kv.app.copyText(Artist.epkText(kv.epkFull, kv.lang), Fq.t("EPK copied")) }
                            FqButton { text: Fq.t("Download PNG"); onClicked: { saveDialog.currentFile = "file://" + StandardPaths.writableLocation(StandardPaths.DownloadLocation).toString().replace(/^file:\/\//, "") + "/epk-" + (kv.epkFull.name || "artist").toLowerCase().replace(/[^a-z0-9]+/g, "-") + ".png"; saveDialog.open() } } }
                        MText { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.faint; text: Fq.t("Paste the text in an email or DM, or attach the PNG.") }
                    }
                }
            }
        }
    }
    property string lang: Fq.lang

    function urlPath(u) { return decodeURIComponent(String(u).replace(/^file:\/\//, "")) }
    FileDialog { id: photoDialog; title: Fq.t("Choose a photo"); nameFilters: [Fq.t("Images (*.png *.jpg *.jpeg *.webp *.heic)")]
        onAccepted: {
            var url = String(selectedFile)
            if (!kv.app.canImportImages) { store.photo = url; return }
            kv.app.callVia("freequencies_core", "importImage", [kv.urlPath(url)], function (r) { var res = kv.app.j(r, {}); store.photo = res && res.ok && res.path ? "file://" + res.path : url })
        } }
    FileDialog { id: saveDialog; title: Fq.t("Save the image"); fileMode: FileDialog.SaveFile; nameFilters: [Fq.t("PNG image (*.png)")]
        onAccepted: { var p = kv.urlPath(selectedFile); if (!/\.png$/i.test(p)) p += ".png"
            sheet.grabToImage(function (res) { var ok = res.saveToFile(p); kv.app.notify(ok ? Fq.t("Saved ") + p.split("/").pop() : Fq.t("Couldn't save the image there."), !ok) }, Qt.size(sheet.width, sheet.height)) } }
}
