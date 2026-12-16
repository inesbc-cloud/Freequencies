// Network → Artist pool (ADR 0015): artists add themselves so promoters who want a more varied
// line-up know where to start. Self-description is optional and the artist's own; filters only use
// what people chose to share. A shortlist stays on this computer. Embedded in NetworkView's column.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtCore
import ".."
import "../lib/network.js" as Network
import "../lib/pool.js" as Pool
import "../lib/mine.js" as Mine

ColumnLayout {
    id: pv
    property var app
    property var net                       // NetworkView: mine(), onlyMine, canMod, askRemove() (ADR 0019)
    property var anchor
    property string me: ""
    property string today: ""
    property string query: ""
    property var netPopup
    property string does: ""
    property string open_: ""
    property string self_: ""
    property string gigs: ""
    property string stage: ""
    property bool onlyShort: false
    property bool guideOpen: false
    property var shortlist: ({})
    Settings { id: shortStore; category: "freequencies-pool"; property string ids: "{}" }
    Component.onCompleted: { try { pv.shortlist = JSON.parse(shortStore.ids) || {} } catch (e) { pv.shortlist = {} } }
    function toggleShort(id) { var s = {}; for (var k in pv.shortlist) s[k] = true; if (s[id]) delete s[id]; else s[id] = true; pv.shortlist = s; shortStore.ids = JSON.stringify(s) }
    readonly property var all: anchor ? Pool.entries(anchor, {}, today) : []
    readonly property var facets: Pool.facets(all)
    readonly property var list: anchor ? Pool.entries(anchor, { does: does, open: open_, self: self_, gigs: gigs, stage: stage, q: query, shortlist: onlyShort ? shortlist : null }, today)
                                          .filter(function (x) { return !pv.net || !pv.net.onlyMine || pv.net.mine(x) }) : []
    readonly property var mineAll: pv.net ? pv.all.filter(function (x) { return pv.net.mine(x) }) : []
    readonly property var myEntry: mineAll.length ? mineAll[0] : (anchor ? Pool.mine(anchor, me) : null)
    readonly property var dupes: Mine.dupes(pv.all, function (x) { return x.d.name })
    readonly property int nShort: Object.keys(shortlist).length
    spacing: 10

    // intro + the artist's own button
    Rectangle {
        Layout.fillWidth: true; Layout.preferredHeight: intro.implicitHeight + 28; color: Fq.mantle; border.width: Fq.bw; border.color: Fq.line
        ColumnLayout { id: intro; x: 14; y: 14; width: parent.width - 28; spacing: 6
            RowLayout { Layout.fillWidth: true; spacing: 10
                DText { Layout.fillWidth: true; text: Fq.t("ARTIST POOL"); size: 28; color: Fq.text }
                FqButton { visible: !pv.myEntry; primary: true; text: Fq.t("+ Add myself")
                    onClicked: pv.netPopup.openFor("pool", null, null, { updated: pv.today }) }
                FqButton { visible: !!pv.myEntry; text: Fq.t("Edit my entry")
                    onClicked: pv.netPopup.openFor("pool", pv.myEntry, null, { updated: pv.today }) } }
            FText { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub; font.pixelSize: 13
                text: Fq.t("For promoters who want a more varied line-up and don't know where to start. Artists add themselves, say what they want to share, and can change or leave at any time. Everyone in Lisboa sees it, including people who join later, and it never goes into public copies. Leaving removes your entry, but can't wipe copies people already had.") }
            FText { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub; font.pixelSize: 12
                text: Fq.t("“Marginalised communities” is one tag for everyone who chooses it: migrants, BIPOC and racialised people, LGBTQIA+ people, people on low incomes, disabled people, women. Nobody has to say which. “Emerging” means playing for 2 years or less, “Veteran” 10 years or more, from the year each artist gives.") }
            FText { visible: pv.mineAll.length > 1; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.warn; font.pixelSize: 12
                text: Fq.t("You added %1 entries here. Keep one: use “remove” on the others (tick “Only mine” to see just yours).", [pv.mineAll.length]) }
            Link { text: pv.guideOpen ? Fq.t("Where to start ▴") : Fq.t("Where to start ▾"); onClicked: pv.guideOpen = !pv.guideOpen }
            ColumnLayout { visible: pv.guideOpen; Layout.fillWidth: true; spacing: 4
                Repeater { model: Pool.GUIDE
                    delegate: FText { required property var modelData; Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: 13; text: "— " + Fq.t(modelData) } }
                FText { Layout.topMargin: 6; color: Fq.faint; font.pixelSize: 12; text: Fq.t("Wider networks") }
                Repeater { model: Pool.ELSEWHERE
                    delegate: RowLayout { required property var modelData; Layout.fillWidth: true; spacing: 12
                        Link { Layout.fillWidth: true; wrapMode: Text.Wrap; text: Fq.t(modelData.l) + " ↗"; onClicked: Fq.openLink(modelData.u) }
                        Link { text: Fq.t("copy link"); tone: Fq.faint; onClicked: pv.app.copyText(modelData.u) } } } }
        }
    }

    // filters: only counts of what people shared about themselves
    GridLayout {
        Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 6
        FText { text: Fq.t("Does"); color: Fq.faint; font.pixelSize: 12; Layout.alignment: Qt.AlignTop; Layout.topMargin: 5 }
        Flow { Layout.fillWidth: true; spacing: 6
            Chip { text: Fq.t("Any"); on: pv.does === ""; onClicked: pv.does = "" }
            Repeater { model: Network.POOL_DOES.filter(function (x) { return pv.facets["does:" + x] })
                delegate: Chip { required property var modelData; text: Fq.t(modelData) + " " + pv.facets["does:" + modelData]; on: pv.does === modelData; onClicked: pv.does = (pv.does === modelData ? "" : modelData) } } }
        FText { text: Fq.t("Experience"); color: Fq.faint; font.pixelSize: 12; Layout.alignment: Qt.AlignTop; Layout.topMargin: 5 }
        Flow { Layout.fillWidth: true; spacing: 6
            Chip { text: Fq.t("Any"); on: pv.gigs === ""; onClicked: pv.gigs = "" }
            Repeater { model: Network.POOL_GIGS.filter(function (x) { return pv.facets["gigs:" + x] })
                delegate: Chip { required property var modelData; text: Fq.t(modelData) + " " + pv.facets["gigs:" + modelData]; on: pv.gigs === modelData; onClicked: pv.gigs = (pv.gigs === modelData ? "" : modelData) } } }
        FText { text: Fq.t("Career"); color: Fq.faint; font.pixelSize: 12; Layout.alignment: Qt.AlignTop; Layout.topMargin: 5 }
        Flow { Layout.fillWidth: true; spacing: 6
            Chip { text: Fq.t("Any"); on: pv.stage === ""; onClicked: pv.stage = "" }
            Repeater { model: Pool.STAGES
                delegate: Chip { required property var modelData; text: Fq.t(modelData) + " " + (pv.facets["stage:" + modelData] || 0); on: pv.stage === modelData; onClicked: pv.stage = (pv.stage === modelData ? "" : modelData) } } }
        FText { text: Fq.t("Open to"); color: Fq.faint; font.pixelSize: 12; Layout.alignment: Qt.AlignTop; Layout.topMargin: 5 }
        Flow { Layout.fillWidth: true; spacing: 6
            Chip { text: Fq.t("Any"); on: pv.open_ === ""; onClicked: pv.open_ = "" }
            Repeater { model: Network.POOL_OPEN.filter(function (x) { return pv.facets["open:" + x] })
                delegate: Chip { required property var modelData; text: Fq.t(modelData) + " " + pv.facets["open:" + modelData]; on: pv.open_ === modelData; onClicked: pv.open_ = (pv.open_ === modelData ? "" : modelData) } } }
        FText { text: Fq.t("Describe themselves as"); color: Fq.faint; font.pixelSize: 12; Layout.alignment: Qt.AlignTop; Layout.topMargin: 5 }
        Flow { Layout.fillWidth: true; spacing: 6
            Chip { text: Fq.t("Anyone"); on: pv.self_ === ""; accent: Fq.pink; onClicked: pv.self_ = "" }
            Repeater { model: Network.POOL_SELF.filter(function (x) { return pv.facets["self:" + x] })
                delegate: Chip { required property var modelData; accent: Fq.pink; text: Fq.t(modelData) + " " + pv.facets["self:" + modelData]; on: pv.self_ === modelData; onClicked: pv.self_ = (pv.self_ === modelData ? "" : modelData) } } }
        Item { width: 1; height: 1 }
        Chip { text: Fq.t("My shortlist (%1)", [pv.nShort]); on: pv.onlyShort; enabled_: pv.nShort > 0 || pv.onlyShort; onClicked: pv.onlyShort = !pv.onlyShort }
    }

    FText { visible: pv.list.length === 0; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub; font.pixelSize: 13
        text: pv.all.length === 0 ? Fq.t("Nobody in the pool yet. Artists add themselves: share this tab with the people you'd love to book.") : Fq.t("Nothing matches.") }
    GridLayout {
        Layout.fillWidth: true; columns: Math.max(1, Math.floor(pv.width / 340)); columnSpacing: -1; rowSpacing: -1
        Repeater { model: pv.list
            delegate: Rectangle {
                id: pc
                required property var modelData
                readonly property var d: modelData.d
                readonly property bool starred: !!pv.shortlist[modelData.id]
                Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredHeight: pcc.implicitHeight + 24; color: Fq.mantle; border.width: Fq.bw; border.color: Fq.line
                opacity: modelData.stale ? 0.7 : 1
                ColumnLayout { id: pcc; x: 14; y: 12; width: parent.width - 28; spacing: 4
                    RowLayout { Layout.fillWidth: true; spacing: 8
                        DText { Layout.fillWidth: true; elide: Text.ElideRight; text: (pc.d.name || "").toUpperCase(); size: 26 }
                        FText { visible: !!pc.d.pronouns; color: Fq.faint; font.pixelSize: 12; textFormat: Text.PlainText; text: pc.d.pronouns || "" }
                        FText { text: pc.starred ? "★" : "☆"; color: pc.starred ? Fq.lime : Fq.faint; font.pixelSize: 18
                            ToolTip.visible: stMA.containsMouse; ToolTip.text: Fq.t("Shortlist (only on this computer)")
                            MouseArea { id: stMA; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pv.toggleShort(pc.modelData.id) } } }
                    FText { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub; font.pixelSize: 12; textFormat: Text.PlainText
                        text: [(pc.d.does || []).map(function (x) { return Fq.t(x) }).join(" / "), pc.d.genres || "", pc.d.based || "", pc.d.gigs ? Fq.t(pc.d.gigs) : ""].filter(function (x) { return !!x }).join(" · ") }
                    FText { visible: !!pc.modelData.stage; color: Fq.acid; font.pixelSize: 12; text: pc.modelData.stage ? Fq.t(pc.modelData.stage) + " · " + Fq.t("since %1", [pc.d.since]) : "" }
                    FText { visible: !!pc.d.words; Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: 13; textFormat: Text.PlainText; maximumLineCount: 4; elide: Text.ElideRight; text: pc.d.words ? "“" + pc.d.words + "”" : "" }
                    FText { visible: (pc.d.open || []).length > 0; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub; font.pixelSize: 12; textFormat: Text.PlainText
                        text: Fq.t("Open to: %1", [(pc.d.open || []).map(function (x) { return Fq.t(x) }).join(", ")]) }
                    FText { visible: !!pc.d.access; Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: 12; textFormat: Text.PlainText; text: Fq.t("Access: %1", [pc.d.access || ""]) }
                    FText { visible: (pc.d.self || []).length > 0; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.faint; font.pixelSize: 11; textFormat: Text.PlainText
                        text: (pc.d.self || []).map(function (x) { return Fq.t(x) }).join(" · ") }
                    FText { visible: !!pc.d.fee; Layout.fillWidth: true; color: Fq.acid; font.pixelSize: 12; textFormat: Text.PlainText; text: Fq.t("Fee: %1", [pc.d.fee || ""]) }
                    FText { visible: !!pv.dupes[pc.modelData.id]; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.warn; font.pixelSize: 11
                        text: Fq.t("Same name as another entry: maybe added twice.") }
                    FText { visible: pc.modelData.stale; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.faint; font.pixelSize: 11; text: Fq.t("not updated in a year") }
                    RowLayout { Layout.fillWidth: true; spacing: 14
                        Link { visible: !!pc.d.contact; text: Fq.t("copy contact"); onClicked: pv.app.copyText(pc.d.contact) }
                        Link { visible: /^https?:\/\//.test(pc.d.links || ""); text: Fq.t("listen ↗"); onClicked: Fq.openLink(pc.d.links) }
                        FText { visible: !!pc.d.links && !/^https?:\/\//.test(pc.d.links || ""); color: Fq.sub; font.pixelSize: 12; textFormat: Text.PlainText; text: pc.d.links || "" }
                        Item { Layout.fillWidth: true }
                        OwnLinks { mine: !!pv.net && pv.net.mine(pc.modelData); mod: !!pv.net && pv.net.canMod
                            onEdit: pv.netPopup.openFor("pool", pc.modelData, null, { updated: pv.today }); onRemove: pv.net.askRemove(pc.modelData, pc.d.name) } }
                }
            }
        }
    }
}
