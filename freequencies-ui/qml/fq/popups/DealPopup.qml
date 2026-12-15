// Deal calculator for one artist on one event (ADR 0018): opened from the booking in the line-up.
// Two tabs over the same deal: For you (the promoter: 25/50/75/100% full, break-even, your real
// cost with IVA and withholding) and For the artist (from the fee to what they take home). Tax
// figures are editable defaults for Portugal, not advice. Saved on the event per booking.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import ".."
import "../.."
import "../lib/deal.js" as Deal
import "../lib/money.js" as Money
import "../lib/ext.js" as Ext

Win {
    id: dp
    objectName: "dealPopup"
    property var app
    property var night: null
    property var booking: null                // { id, name, fee, currency }
    property string side: "promoter"          // promoter | artist
    property string type: "flat"
    property bool ivaBack: false
    property int fillIx: 2                    // the fill used for the artist tab and budget lines (75%)
    property var costRows: [{ label: "", amount: "" }, { label: "", amount: "" }, { label: "", amount: "" }]
    signal useFee(real amount)
    readonly property var parsed: Deal.parse({ type: type, fee: feeIn.text, pct: pctIn.text, price: priceIn.text, capacity: capIn.text, other: otherIn.text, costs: costRows,
                                                iva: ivaIn.text, ivaBack: ivaBack, wht: whtIn.text, agent: agentIn.text, acosts: acostsIn.text, booking: booking ? booking.id : "" })
    readonly property var d: parsed.data || null
    readonly property var rows: d ? Deal.table(d) : []
    readonly property var be: d ? Deal.breakEven(d) : null
    readonly property var sel: rows.length ? rows[fillIx] : null
    readonly property var tx: d && sel ? Deal.taxes(d, sel.artist) : null
    readonly property bool byFill: type !== "flat"
    readonly property string fillNote: byFill && sel ? " " + Fq.t("(at %1% full)", [Math.round(sel.fill * 100)]) : ""
    title: "deal.exe"
    parent: Overlay.overlay                   // opened from the booking dialog: sit on the window, not inside it
    width: Math.min(660, (Overlay.overlay ? Overlay.overlay.width : 660) - 40)
    function m(n) { return Money.money(n, booking && booking.currency ? booking.currency : "EUR") }

    function openFor(n, b) {
        night = n || null; booking = b || null; side = "promoter"
        var s = Deal.dealFor(n, b)
        type = Deal.TYPES.indexOf(s.type) >= 0 ? s.type : "flat"
        feeIn.text = s.fee ? String(s.fee) : ""; pctIn.text = s.pct ? String(s.pct) : ""
        priceIn.text = s.price ? String(s.price) : ""; capIn.text = s.capacity ? String(s.capacity) : ""; otherIn.text = s.other ? String(s.other) : ""
        ivaIn.text = s.iva !== undefined ? String(s.iva) : "0"; ivaBack = s.ivaBack === true
        whtIn.text = s.wht !== undefined ? String(s.wht) : "23"
        agentIn.text = s.agent ? String(s.agent) : ""; acostsIn.text = s.acosts ? String(s.acosts) : ""
        var cs = (s.costs || []).map(function (c) { return { label: c.label, amount: String(c.amount) } })
        while (cs.length < 3) cs.push({ label: "", amount: "" })
        costRows = cs
        open()
    }
    function setCost(i, k, v) { var c = costRows.slice(); c[i] = { label: k === "label" ? v : c[i].label, amount: k === "amount" ? v : c[i].amount }; costRows = c }

    component Line: RowLayout {
        property string l: ""
        property string v: ""
        property bool strong: false
        property color tone: Fq.text
        Layout.fillWidth: true; spacing: 8
        FText { Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: 13; font.bold: parent.strong; color: parent.strong ? Fq.text : Fq.sub; text: parent.l }
        FText { font.pixelSize: parent.strong ? 15 : 13; font.bold: parent.strong; color: parent.tone; text: parent.v }
    }

    // whose side
    RowLayout {
        Layout.fillWidth: true; spacing: 8
        Chip { objectName: "dealTabPromoter"; text: Fq.t("For you (promoter)"); on: dp.side === "promoter"; onClicked: dp.side = "promoter" }
        Chip { objectName: "dealTabArtist"; text: Fq.t("For the artist"); on: dp.side === "artist"; onClicked: dp.side = "artist" }
        Item { Layout.fillWidth: true }
        MText { visible: !!dp.booking; text: dp.booking ? (dp.booking.name || "") : ""; caps: true; color: Fq.acid }
    }

    ScrollView {
        Layout.fillWidth: true; Layout.topMargin: 6
        Layout.preferredHeight: Math.min(body.implicitHeight, (Overlay.overlay ? Overlay.overlay.height : 800) - 210)
        contentWidth: availableWidth; clip: true
        ColumnLayout {
            id: body
            width: parent.width; spacing: 7

            // ── the deal (both sides) ──
            Label_ { text: Fq.t("THE DEAL") }
            Flow { Layout.fillWidth: true; spacing: 6
                Repeater { model: Deal.TYPES
                    delegate: Chip { required property var modelData; text: Fq.t(Deal.LABELS[modelData]); on: dp.type === modelData; onClicked: dp.type = modelData } } }
            RowLayout {
                Layout.fillWidth: true; spacing: 8
                ColumnLayout { visible: dp.type !== "door"; Layout.fillWidth: true; spacing: 4
                    Label_ { text: dp.type === "flat" ? Fq.t("FEE (BEFORE TAX)") : Fq.t("GUARANTEE") } Field { id: feeIn; Layout.fillWidth: true; placeholderText: "300" } }
                ColumnLayout { visible: dp.type !== "flat"; Layout.preferredWidth: 110; spacing: 4
                    Label_ { text: dp.type === "door" ? Fq.t("% OF THE DOOR") : Fq.t("% AFTER COSTS") } Field { id: pctIn; Layout.fillWidth: true; placeholderText: "70" } }
            }

            // ── tax (both sides) ──
            Label_ { text: Fq.t("TAX") ; Layout.topMargin: 6 }
            RowLayout {
                Layout.fillWidth: true; spacing: 8
                ColumnLayout { Layout.fillWidth: true; spacing: 4
                    Label_ { text: Fq.t("IVA ON THE ARTIST'S INVOICE %") }
                    RowLayout { spacing: 6
                        Field { id: ivaIn; objectName: "dealIva"; Layout.preferredWidth: 60 }
                        Chip { text: Fq.t("exempt"); on: Number(ivaIn.text) === 0; onClicked: ivaIn.text = "0" }
                        Chip { text: "23%"; on: Number(ivaIn.text) === 23; onClicked: ivaIn.text = "23" } } }
                ColumnLayout { Layout.fillWidth: true; spacing: 4
                    Label_ { text: Fq.t("IRS WITHHELD %") }
                    RowLayout { spacing: 6
                        Field { id: whtIn; objectName: "dealWht"; Layout.preferredWidth: 60 }
                        Chip { text: Fq.t("none"); on: Number(whtIn.text) === 0; onClicked: whtIn.text = "0" }
                        Chip { text: Fq.t("23% PT"); on: Number(whtIn.text) === 23; onClicked: whtIn.text = "23" }
                        Chip { text: Fq.t("25% abroad"); on: Number(whtIn.text) === 25; onClicked: whtIn.text = "25" } } }
            }
            FText { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.faint; font.pixelSize: 11
                text: Fq.t("IVA: an artist playing directly for a promoter is usually exempt (CIVA art. 9), and so is a small business (art. 53); otherwise 23%. IRS: 23% for freelance (category B) work in Portugal, 25% for artists based abroad, none if the artist is exempt or your collective has no organised accounting. Defaults to check with your accountant, not advice.") }

            // ── for you (promoter) ──
            ColumnLayout {
                visible: dp.side === "promoter"; Layout.fillWidth: true; spacing: 7
                RowLayout {
                    Layout.fillWidth: true; Layout.topMargin: 6; spacing: 8
                    ColumnLayout { Layout.fillWidth: true; spacing: 4; Label_ { text: Fq.t("TICKET PRICE") } Field { id: priceIn; Layout.fillWidth: true; placeholderText: "10" } }
                    ColumnLayout { Layout.fillWidth: true; spacing: 4; Label_ { text: Fq.t("CAPACITY") } Field { id: capIn; Layout.fillWidth: true; placeholderText: "200" } }
                    ColumnLayout { Layout.fillWidth: true; spacing: 4; Label_ { text: Fq.t("OTHER INCOME") } Field { id: otherIn; Layout.fillWidth: true; placeholderText: "0" } }
                }
                Label_ { text: Fq.t("COSTS (VENUE, SOUND, PROMO, STAFF…)") }
                Repeater {
                    model: dp.costRows.length
                    delegate: RowLayout { required property int index; Layout.fillWidth: true; spacing: 8
                        Field { Layout.fillWidth: true; text: dp.costRows[index].label; placeholderText: Fq.t("What"); onTextEdited: dp.setCost(index, "label", text) }
                        Field { Layout.preferredWidth: 110; text: dp.costRows[index].amount; placeholderText: "0"; onTextEdited: dp.setCost(index, "amount", text) } }
                }
                Link { visible: dp.costRows.length < 8; text: Fq.t("+ cost"); onClicked: dp.costRows = dp.costRows.concat([{ label: "", amount: "" }]) }
                Chip { text: Fq.t("We can get the IVA back (our collective charges IVA)"); on: dp.ivaBack; onClicked: dp.ivaBack = !dp.ivaBack }
            }

            // ── for the artist ──
            RowLayout {
                visible: dp.side === "artist"; Layout.fillWidth: true; Layout.topMargin: 6; spacing: 8
                ColumnLayout { Layout.fillWidth: true; spacing: 4; Label_ { text: Fq.t("AGENT %") } Field { id: agentIn; Layout.fillWidth: true; placeholderText: "0" } }
                ColumnLayout { Layout.fillWidth: true; spacing: 4; Label_ { text: Fq.t("ARTIST'S OWN COSTS (TRAVEL, GEAR…)") } Field { id: acostsIn; Layout.fillWidth: true; placeholderText: "0" } }
            }

            FText { visible: !!dp.parsed.error; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.warn; font.pixelSize: 12; text: Fq.t(dp.parsed.error || "") }

            // the fill table (promoter), or the fill picker (artist, when the fee depends on the door)
            GridLayout {
                visible: !!dp.d && dp.side === "promoter"; Layout.fillWidth: true; Layout.topMargin: 6; columns: 5; columnSpacing: 12; rowSpacing: 4
                Label_ { text: Fq.t("FULL") } Label_ { text: Fq.t("TICKETS") } Label_ { text: Fq.t("DOOR") } Label_ { text: Fq.t("ARTIST") } Label_ { text: Fq.t("YOU") }
                Repeater {
                    model: dp.rows.length * 5
                    delegate: FText {
                        required property int index
                        readonly property var r: dp.rows[Math.floor(index / 5)]
                        readonly property int c: index % 5
                        font.pixelSize: 13; font.bold: Math.floor(index / 5) === dp.fillIx
                        color: c === 4 ? (r.promoter < 0 ? Fq.red : Fq.lime) : Fq.text
                        text: c === 0 ? Math.round(r.fill * 100) + "%" : c === 1 ? String(r.tickets) : c === 2 ? dp.m(r.door) : c === 3 ? dp.m(r.artist) : dp.m(r.promoter)
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: dp.fillIx = Math.floor(index / 5) }
                    }
                }
            }
            FText { visible: !!dp.d && dp.side === "promoter"; Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: 13
                text: dp.be === null ? Fq.t("At this price and capacity you don't break even.") : Fq.t("You break even at %1 tickets (%2% full).", [dp.be, dp.d && dp.d.capacity ? Math.round(100 * dp.be / dp.d.capacity) : 0]) }
            Flow { visible: !!dp.d && dp.side === "artist" && dp.byFill; Layout.fillWidth: true; spacing: 6
                FText { text: Fq.t("How full:"); color: Fq.sub; font.pixelSize: 12; height: 26; verticalAlignment: Text.AlignVCenter }
                Repeater { model: Deal.FILLS.length
                    delegate: Chip { required property int index; text: Math.round(Deal.FILLS[index] * 100) + "%"; on: dp.fillIx === index; onClicked: dp.fillIx = index } } }

            // the money, line by line
            Rectangle {
                visible: !!dp.tx; Layout.fillWidth: true; Layout.topMargin: 6; Layout.preferredHeight: money.implicitHeight + 24
                color: Fq.mantle; border.width: Fq.bw; border.color: Fq.line
                ColumnLayout {
                    id: money
                    x: 12; y: 12; width: parent.width - 24; spacing: 4
                    // promoter
                    Line { visible: dp.side === "promoter"; l: Fq.t("The artist's fee") + dp.fillNote; v: dp.tx ? dp.m(dp.tx.fee) : "" }
                    Line { visible: dp.side === "promoter" && !!dp.tx && dp.tx.iva > 0; l: Fq.t("+ IVA on their invoice") + (dp.ivaBack ? " " + Fq.t("(you get it back)") : ""); v: dp.tx ? dp.m(dp.tx.iva) : "" }
                    Line { visible: dp.side === "promoter" && !!dp.tx && dp.tx.wht > 0; l: Fq.t("− IRS you withhold and pay to Finanças (by the 20th of next month)"); v: dp.tx ? dp.m(dp.tx.wht) : "" }
                    Line { visible: dp.side === "promoter"; l: Fq.t("You transfer to the artist"); v: dp.tx ? dp.m(dp.tx.paid) : "" }
                    Line { visible: dp.side === "promoter"; strong: true; tone: Fq.acid; l: Fq.t("What the artist really costs you"); v: dp.tx ? dp.m(dp.tx.cost) : "" }
                    // artist
                    Line { visible: dp.side === "artist"; l: Fq.t("Fee") + dp.fillNote; v: dp.tx ? dp.m(dp.tx.fee) : "" }
                    Line { visible: dp.side === "artist" && !!dp.tx && dp.tx.iva > 0; l: Fq.t("+ IVA you add to the invoice, then pay to the State"); v: dp.tx ? "± " + dp.m(dp.tx.iva) : "" }
                    Line { visible: dp.side === "artist" && !!dp.tx && dp.tx.wht > 0; l: Fq.t("− IRS withheld by the promoter (an advance on your yearly IRS)"); v: dp.tx ? dp.m(dp.tx.wht) : "" }
                    Line { visible: dp.side === "artist"; l: Fq.t("Lands in your account"); v: dp.tx ? dp.m(dp.tx.paid) : "" }
                    Line { visible: dp.side === "artist" && !!dp.tx && dp.tx.agent > 0; l: Fq.t("− Agent"); v: dp.tx ? dp.m(dp.tx.agent) : "" }
                    Line { visible: dp.side === "artist" && !!dp.tx && dp.tx.own > 0; l: Fq.t("− Your own costs"); v: dp.tx ? dp.m(dp.tx.own) : "" }
                    Line { visible: dp.side === "artist"; strong: true; tone: dp.tx && dp.tx.keeps < 0 ? Fq.red : Fq.acid; l: Fq.t("You take home"); v: dp.tx ? dp.m(dp.tx.keeps) : "" }
                }
            }
            FText { visible: !!dp.d && dp.side === "promoter"; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.faint; font.pixelSize: 11
                text: Fq.t("Tap a row to pick the fill used for the artist's side and the budget.") }
        }
    }
    RowLayout {
        Layout.fillWidth: true; Layout.topMargin: 8; spacing: 8
        Link { visible: !!dp.tx; text: Fq.t("use as the booking's fee"); onClicked: { dp.useFee(dp.tx.fee); dp.app.notify(Fq.t("Fee set: save the booking to keep it.")) } }
        Item { Layout.fillWidth: true }
        FqButton { text: Fq.t("Close"); onClicked: dp.close() }
        FqButton { visible: !!dp.night; enabled: !!dp.d; text: Fq.t("Add to budget"); onClicked: dp.app.addDealToBudget(dp.night, dp.d, Deal.FILLS[dp.fillIx], dp.booking ? dp.booking.name : "") }
        FqButton { visible: !!dp.night; enabled: !!dp.d; primary: true; text: Fq.t("Save the deal")
            onClicked: { var bid = dp.booking ? dp.booking.id : ""; dp.app.putLatest(dp.night, "deal", dp.d, Fq.t("Deal saved"), function (x) { return (x.booking || "") === bid }); dp.close() } }
    }
}
