// Network: what collectives share with each other in Lisboa — a community board (looking for,
// offering, selling, buying, swaps), a venue directory, a gear library, a crew pool, and polls
// (quick votes and "when can you?"), an artist pool and a map (ADR 0015). One place, one search box.
// Tabs since ADR 0018/0022: Notice board · People (artists | crew) · Venues (list | map) ·
// Trocas (offers & needs | gear to lend) · Press · Polls · Ideas for the app.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import ".."
import "../.."
import "../sections"
import "../popups"
import "../lib/network.js" as Network
import "../lib/nights.js" as Nights

Item {
    id: nv
    objectName: "networkView"
    property var app
    property string tab: "board"             // board | pool | venues | map | aid | gear | crew | media | polls | ideas
    readonly property string group: tab === "pool" || tab === "crew" ? "people" : tab === "map" ? "venues" : tab === "aid" || tab === "gear" ? "trocas" : tab
    property string aidKind: ""              // "" | offer | need (ADR 0022)
    property string beat: ""
    property string postType: ""
    property string postTopic: ""
    property string query: ""
    property string skill: ""
    readonly property var anchor: app.networkAnchor
    readonly property string me: anchor ? app.meOn(anchor) : ""
    // your own entries (ADR 0019): "Only mine" shows just what you added; edit/remove on each
    property bool onlyMine: false
    readonly property bool canMod: anchor ? app.canModerate(anchor) : false
    function mine(x) { return !!x && !!nv.anchor && nv.app.isMineOn(nv.anchor, x.author) }
    function own(list) { return nv.onlyMine ? (list || []).filter(function (x) { return nv.mine(x) }) : list }
    function askRemove(x, label) {
        confirm.ask(Fq.t("Remove?"), Fq.t("Remove “%1”? Everyone in Lisboa stops seeing it. This can't be undone.", [label || Fq.t("this entry")]), function () { nv.app.deleteNet(x.id) })
    }
    readonly property string today: Fq.fmtDate(new Date(app.nowTick), "yyyy-MM-dd").replace(/[^\d-]/g, "")
    readonly property var venues: own(Network.search(Network.list(anchor, "venue"), query))
    readonly property var gear: own(Network.search(Network.list(anchor, "gear"), query))
    readonly property var crew: Network.search(Network.list(anchor, "crew"), query).filter(function (c) { return (!nv.skill || (c.d.skills || []).indexOf(nv.skill) >= 0) && (!nv.onlyMine || nv.mine(c)) })
    readonly property var polls: anchor ? Network.pollsOf(anchor) : []
    readonly property var media: Network.search(Network.list(anchor, "media"), query).filter(function (m) { return (!nv.beat || (m.d.beats || []).indexOf(nv.beat) >= 0) && (!nv.onlyMine || nv.mine(m)) })
    readonly property var avails: anchor ? Network.availsOf(anchor) : []
    readonly property var board: anchor ? own(Network.search(Network.boardOf(anchor, postType, postTopic, today), query)) : []
    readonly property var aid: anchor ? own(Network.search(Network.aidOf(anchor, aidKind, today), query)) : []
    // ideas for the app (ADR 0022): one vote per person; only organisers' Planned/Done counts
    function organiser(a) { var c = nv.anchor ? nv.app.calOfEv(nv.anchor) : null; if (!c || !a) return false; if (c.owner === a) return true; var r = (c.roles || {})[a]; return r === "editor" || r === "admin" }
    readonly property var ideas: anchor ? own(Network.search(Network.ideasOf(anchor, function (a) { return nv.app.isMineOn(nv.anchor, a) }, nv.organiser), query)) : []
    function vote(idea) {
        if (idea.myVote) nv.app.deleteNet(idea.myVote)
        else nv.app.postNet("idea-vote", { idea: idea.id }, "", Fq.t("Vote counted"))
    }
    function setStatus(idea, st) { nv.app.postNet("idea-status", { idea: idea.id, status: st }, "", Fq.t("Saved")) }
    readonly property var usedVenues: app.venuesInUse
    readonly property var missing: Network.missingVenues(usedVenues, Network.list(anchor, "venue"))
    property alias dlgNet: netPopup

    Flickable {
        anchors.fill: parent
        clip: true; contentWidth: width; contentHeight: col.implicitHeight + 40
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}
        ColumnLayout {
            id: col
            width: Math.min(parent.width - 12, 1080); x: (parent.width - width) / 2; spacing: 12   // a readable width, centred
            RowLayout {
                Layout.fillWidth: true; spacing: 10
                DText { text: Fq.t("NETWORK"); size: 40; color: Fq.text }
                Item { Layout.fillWidth: true }
                // tabs (ADR 0018/0022): People = artists + crew, Venues = list + map, Trocas = offers & needs + gear
                Repeater { model: [{ k: "board", l: "Notice board" }, { k: "people", l: "People", first: "pool" }, { k: "venues", l: "Venues" }, { k: "trocas", l: "Mutual aid", first: "aid" }, { k: "media", l: "Press" }, { k: "polls", l: "Polls" }, { k: "ideas", l: "Ideas for the app" }]
                    delegate: Chip { required property var modelData; objectName: "netTab_" + modelData.k; text: Fq.t(modelData.l); on: nv.group === modelData.k
                        onClicked: { if (nv.group !== modelData.k) nv.tab = modelData.first || modelData.k; nv.query = ""; search.text = "" } } }
            }
            Flow {
                visible: !!nv.anchor && (nv.group === "people" || nv.group === "venues" || nv.group === "trocas"); Layout.fillWidth: true; spacing: 6
                Repeater { model: nv.group === "people" ? [{ k: "pool", l: "Artists" }, { k: "crew", l: "Crew" }] : nv.group === "trocas" ? [{ k: "aid", l: "Offers & needs" }, { k: "gear", l: "Gear to lend" }] : [{ k: "venues", l: "List" }, { k: "map", l: "Map" }]
                    delegate: Chip { required property var modelData; text: Fq.t(modelData.l); accent: Fq.acid; on: nv.tab === modelData.k; onClicked: nv.tab = modelData.k } }
            }
            FText { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub; font.pixelSize: 13
                text: nv.group === "trocas" ? Fq.t("Mutual aid: give what you can, ask for what you need. No money, no ratings, nobody keeps score. Offer a skill, a hand, a lift or a lend; ask without explaining yourself. Write to the person directly, and mark it done when it's sorted.")
                    : nv.group === "ideas" ? Fq.t("This app is made by the people who use it. Suggest what would help you, and vote for the ideas you want too (one vote each, you can take it back). The most wanted ideas go first in the next update.")
                    : Fq.t("Shared between every collective in the Lisboa calendar: a board for finding bandmates, selling gear and swapping skills; venues you know, gear you can lend, people who can work a shift.") }

            // not set up
            Rectangle {
                visible: !nv.anchor; Layout.fillWidth: true; Layout.preferredHeight: su.implicitHeight + 32; color: Fq.mantle; border.width: Fq.bw; border.color: Fq.line
                ColumnLayout { id: su; x: 16; y: 16; width: parent.width - 32; spacing: 8
                    DText { text: nv.app.communityCal ? Fq.t("START THE NETWORK") : Fq.t("FIRST, THE LISBOA CALENDAR"); size: 28 }
                    FText { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub; font.pixelSize: 13
                        text: nv.app.communityCal ? Fq.t("One click and everyone in Lisboa can share venues, gear, crew and polls here.")
                                                  : Fq.t("The Network lives in the shared Lisboa calendar. Set it up (or join it with its link) first.") }
                    FqButton { primary: true; text: nv.app.communityCal ? (nv.app.networkBusy ? Fq.t("Setting up…") : Fq.t("Start the network")) : (nv.app.lisboaBusy ? Fq.t("Setting up…") : Fq.t("Set up the Lisboa calendar"))
                        onClicked: nv.app.communityCal ? nv.app.setupNetwork() : nv.app.setupLisboa() } }
            }

            RowLayout {
                visible: !!nv.anchor; Layout.fillWidth: true; spacing: 8
                Field { id: search; Layout.fillWidth: true; placeholderText: nv.tab === "media" ? Fq.t("Search press: name, outlet, city…") : nv.tab === "pool" ? Fq.t("Search artists: name, sound, city…") : nv.tab === "board" ? Fq.t("Search the board: synth, drummer, decor…") : nv.tab === "venues" ? Fq.t("Search venues: name, area, gear…") : nv.tab === "gear" ? Fq.t("Search gear…") : nv.tab === "crew" ? Fq.t("Search people…") : Fq.t("Search…")
                    visible: nv.tab !== "polls" && nv.tab !== "map"; onTextChanged: nv.query = text }
                Item { visible: nv.tab === "polls" || nv.tab === "map"; Layout.fillWidth: true }
                Chip { objectName: "onlyMine"; visible: nv.tab !== "polls" && nv.tab !== "map"; text: Fq.t("Only mine"); on: nv.onlyMine; onClicked: nv.onlyMine = !nv.onlyMine }
                FqButton { visible: nv.tab === "aid"; text: Fq.t("+ Ask for help"); onClicked: netPopup.openFor("post", null, null, {}, { type: "Looking for", topic: "Skills" }) }
                FqButton { visible: nv.tab !== "pool"; primary: true; text: nv.tab === "aid" ? Fq.t("+ Offer") : nv.tab === "ideas" ? Fq.t("+ Idea") : nv.tab === "map" ? Fq.t("+ Venue") : nv.tab === "media" ? Fq.t("+ Media contact") : nv.tab === "board" ? Fq.t("+ Post") : nv.tab === "venues" ? Fq.t("+ Venue") : nv.tab === "gear" ? Fq.t("+ Gear") : nv.tab === "crew" ? Fq.t("+ Join the crew pool") : Fq.t("+ Poll")
                    onClicked: nv.tab === "aid" ? netPopup.openFor("post", null, null, {}, { type: "Offering", topic: "Skills" }) : netPopup.openFor(nv.tab === "board" ? "post" : nv.tab === "ideas" ? "idea" : nv.tab === "venues" || nv.tab === "map" ? "venue" : nv.tab === "polls" ? "poll" : nv.tab, null, null) }
            }

            // ── board ──
            Flow { visible: !!nv.anchor && nv.tab === "board"; Layout.fillWidth: true; spacing: 6
                Chip { text: Fq.t("All posts"); on: nv.postType === ""; onClicked: nv.postType = "" }
                Repeater { model: Network.POST_TYPES
                    delegate: Chip { required property var modelData; text: Fq.t(modelData); on: nv.postType === modelData; onClicked: nv.postType = (nv.postType === modelData ? "" : modelData) } }
                Item { width: 12; height: 1 }
                Repeater { model: Network.POST_TOPICS
                    delegate: Chip { required property var modelData; text: Fq.t(modelData); accent: Fq.acid; on: nv.postTopic === modelData; onClicked: nv.postTopic = (nv.postTopic === modelData ? "" : modelData) } } }
            FText { visible: !!nv.anchor && nv.tab === "board" && nv.board.length === 0; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub; font.pixelSize: 13
                text: nv.query || nv.postType || nv.postTopic ? Fq.t("Nothing matches.") : Fq.t("Nothing on the board yet. Looking for a drummer, selling a synth, or offering a DJ set in exchange for decor? Post it.") }
            // ── trocas: the board's offers, needs and swaps without money, same cards (ADR 0022) ──
            Flow { visible: !!nv.anchor && nv.tab === "aid"; Layout.fillWidth: true; spacing: 6
                Repeater { model: [{ k: "", l: "Everything" }, { k: "offer", l: "On offer" }, { k: "need", l: "Needed" }]
                    delegate: Chip { required property var modelData; text: Fq.t(modelData.l); on: nv.aidKind === modelData.k; onClicked: nv.aidKind = modelData.k } } }
            FText { visible: !!nv.anchor && nv.tab === "aid" && nv.aid.length === 0; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub; font.pixelSize: 13
                text: nv.query || nv.aidKind ? Fq.t("Nothing matches.") : Fq.t("Nothing here yet. Can you fix a cable, lend a van, teach Ableton, cook for a crew? Offer it. Need a hand? Ask, it's what this is for.") }
            Repeater {
                model: nv.anchor ? (nv.tab === "board" ? nv.board : nv.tab === "aid" ? nv.aid : []) : []
                delegate: Rectangle {
                    id: bp
                    required property var modelData
                    readonly property var d: modelData.d
                    readonly property bool mine: nv.mine(modelData)
                    readonly property var answers: Network.answersOf(nv.anchor, modelData.id)
                    property bool showAll: false
                    Layout.fillWidth: true; Layout.preferredHeight: bpc.implicitHeight + 22; color: Fq.mantle; border.width: Fq.bw; border.color: Fq.line
                    opacity: modelData.done ? 0.6 : 1
                    ColumnLayout { id: bpc; x: 14; y: 11; width: parent.width - 28; spacing: 4
                        RowLayout { Layout.fillWidth: true; spacing: 8
                            Badge { text: Fq.t(bp.d.type || ""); tone: bp.d.type === "Swap" ? Fq.pink : bp.d.type === "Selling" || bp.d.type === "Buying" ? Fq.signal : Fq.lime }
                            Badge { visible: !!bp.d.topic; text: Fq.t(bp.d.topic || ""); tone: Fq.faint }
                            FText { Layout.fillWidth: true; font.pixelSize: 15; font.bold: true; elide: Text.ElideRight; textFormat: Text.PlainText; text: bp.d.title || "" }
                            Badge { visible: bp.modelData.done; text: bp.d.status === "Done" ? Fq.t("done") : Fq.t("expired"); tone: Fq.faint }
                            FText { visible: !!bp.d.price; font.pixelSize: 14; color: Fq.acid; textFormat: Text.PlainText; text: bp.d.price || "" }
                            Link { visible: bp.mine && !bp.modelData.done; text: Fq.t("mark done"); tone: Fq.faint
                                onClicked: { var dd = {}; for (var k in bp.d) dd[k] = bp.d[k]; dd.status = "Done"; nv.app.postNet("post", dd, bp.modelData.id, Fq.t("Saved")) } }
                            OwnLinks { mine: bp.mine; mod: nv.canMod; onEdit: netPopup.openFor("post", bp.modelData, null); onRemove: nv.askRemove(bp.modelData, bp.d.title) } }
                        FText { visible: !!bp.d.text; Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: 13; textFormat: Text.PlainText; text: bp.d.text || "" }
                        FText { visible: !!(bp.d.offer || bp.d.want); Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: 13; color: Fq.pink; textFormat: Text.PlainText
                            text: (bp.d.offer ? Fq.t("Gives: %1", [bp.d.offer]) : "") + (bp.d.offer && bp.d.want ? "  ⇄  " : "") + (bp.d.want ? Fq.t("Would like: %1", [bp.d.want]) : "") }
                        FText { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub; font.pixelSize: 12; textFormat: Text.PlainText
                            text: [bp.d.contact || "", bp.d.until ? Fq.t("until %1", [bp.d.until]) : ""].filter(function (x) { return !!x }).join(" · ") }
                        Repeater { model: bp.showAll ? bp.answers : bp.answers.slice(-3)
                            delegate: RowLayout { required property var modelData; Layout.fillWidth: true; spacing: 8
                                FText { Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: 12; textFormat: Text.PlainText; color: Fq.text
                                    text: "↳ " + (modelData.author === bp.modelData.author ? Fq.t("(poster) ") : "") + modelData.d.text }
                                OwnLinks { mine: nv.mine(modelData); mod: nv.canMod; canEdit: false; onRemove: nv.askRemove(modelData, modelData.d.text) } } }
                        RowLayout { spacing: 14
                            Link { visible: bp.answers.length > 3 && !bp.showAll; text: Fq.t("all %1 replies", [bp.answers.length]); tone: Fq.faint; onClicked: bp.showAll = true }
                            Link { visible: !bp.modelData.done; text: Fq.t("reply"); onClicked: netPopup.openFor("answer", null, null, { post: bp.modelData.id }) } }
                    }
                }
            }

            // ── artist pool and map (own files, ADR 0015) ──
            PoolView { visible: !!nv.anchor && nv.tab === "pool"; Layout.fillWidth: true; app: nv.app; net: nv; anchor: nv.anchor; me: nv.me; today: nv.today; query: nv.query; netPopup: netPopup }
            MapView { visible: !!nv.anchor && nv.tab === "map"; Layout.fillWidth: true; app: nv.app; anchor: nv.anchor; me: nv.me; netPopup: netPopup }

            // ── venues ──
            Flow { visible: !!nv.anchor && nv.tab === "venues" && nv.missing.length > 0; Layout.fillWidth: true; spacing: 6
                FText { text: Fq.t("From your events, not in the directory yet:"); color: Fq.faint; font.pixelSize: 12; height: 26; verticalAlignment: Text.AlignVCenter }
                Repeater { model: nv.missing.slice(0, 8)
                    delegate: Chip { required property var modelData; text: "+ " + modelData; onClicked: netPopup.openFor("venue", null, null, {}, { name: modelData }) } } }
            FText { visible: !!nv.anchor && nv.tab === "venues" && nv.venues.length === 0; color: Fq.sub; font.pixelSize: 13; text: nv.query ? Fq.t("Nothing matches “%1”.", [nv.query]) : Fq.t("No venues yet. Add the ones you know.") }
            GridLayout {
                visible: !!nv.anchor && nv.tab === "venues"; Layout.fillWidth: true; columns: Math.max(1, Math.floor(col.width / 320)); columnSpacing: -1; rowSpacing: -1
                Repeater { model: nv.venues
                    delegate: Rectangle {
                        id: vc
                        required property var modelData
                        readonly property var d: modelData.d
                        Layout.fillWidth: true; Layout.preferredHeight: vcc.implicitHeight + 26; color: Fq.mantle; border.width: Fq.bw; border.color: Fq.line
                        ColumnLayout { id: vcc; x: 14; y: 13; width: parent.width - 28; spacing: 3
                            RowLayout { Layout.fillWidth: true
                                DText { Layout.fillWidth: true; elide: Text.ElideRight; text: (vc.d.name || "").toUpperCase(); size: 26 }
                                OwnLinks { mine: nv.mine(vc.modelData); mod: nv.canMod; onEdit: netPopup.openFor("venue", vc.modelData, null); onRemove: nv.askRemove(vc.modelData, vc.d.name) } }
                            FText { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub; font.pixelSize: 12; textFormat: Text.PlainText
                                text: [vc.d.area || "", vc.d.capacity ? Fq.t("%1 people", [vc.d.capacity]) : "", vc.d.deal || ""].filter(function (x) { return !!x }).join(" · ") }
                            FText { visible: !!vc.d.access; Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: 12; textFormat: Text.PlainText; text: "♿ " + (vc.d.access || "") }
                            FText { visible: !!vc.d.tech; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.faint; font.pixelSize: 12; textFormat: Text.PlainText; maximumLineCount: 3; elide: Text.ElideRight; text: vc.d.tech || "" }
                            FText { visible: !!vc.d.contact; Layout.fillWidth: true; color: Fq.acid; font.pixelSize: 12; textFormat: Text.PlainText; text: vc.d.contact || "" }
                            RowLayout { spacing: 14
                                Link { text: Fq.t("map ↗"); onClicked: Fq.openLink("https://www.openstreetmap.org/search?query=" + encodeURIComponent((vc.d.name || "") + ", " + (vc.d.area || "Lisboa"))) }
                                Link { visible: nv.usedVenues.some(function (u) { return u.toLowerCase() === (vc.d.name || "").toLowerCase() }); text: Fq.t("show events")
                                    onClicked: nv.app.showCalendar("board") } }
                        }
                    }
                }
            }

            // ── gear ──
            FText { visible: !!nv.anchor && nv.tab === "gear" && nv.gear.length === 0; color: Fq.sub; font.pixelSize: 13; text: nv.query ? Fq.t("Nothing matches “%1”.", [nv.query]) : Fq.t("Nothing to lend yet. Share what your collective can lend.") }
            Repeater {
                model: nv.tab === "gear" && nv.anchor ? nv.gear : []
                delegate: Rectangle {
                    id: gr
                    required property var modelData
                    readonly property var d: modelData.d
                    readonly property bool mine: nv.mine(modelData)
                    readonly property var reqs: Network.borrowsOf(nv.anchor, modelData.id)
                    readonly property bool out: Network.outOn(nv.anchor, modelData.id, nv.today)
                    Layout.fillWidth: true; Layout.preferredHeight: grc.implicitHeight + 22; color: Fq.mantle; border.width: Fq.bw; border.color: Fq.line
                    ColumnLayout { id: grc; x: 14; y: 11; width: parent.width - 28; spacing: 4
                        RowLayout { Layout.fillWidth: true; spacing: 10
                            FText { Layout.fillWidth: true; font.pixelSize: 15; font.bold: true; textFormat: Text.PlainText; text: (gr.d.qty > 1 ? gr.d.qty + " × " : "") + (gr.d.item || "") }
                            Badge { text: gr.out ? Fq.t("out today") : Fq.t("available today"); tone: gr.out ? Fq.warn : Fq.lime }
                            OwnLinks { mine: gr.mine; mod: nv.canMod; onEdit: netPopup.openFor("gear", gr.modelData, null); onRemove: nv.askRemove(gr.modelData, gr.d.item) }
                            Link { visible: !gr.mine; text: Fq.t("ask to borrow"); onClicked: netPopup.openFor("borrow", null, null, { gear: gr.modelData.id }) } }
                        FText { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub; font.pixelSize: 12; textFormat: Text.PlainText
                            text: [Fq.t("lent by %1", [gr.d.owner || "—"]), gr.d.contact || "", gr.d.notes || ""].filter(function (x) { return !!x }).join(" · ") }
                        Repeater { model: gr.reqs
                            delegate: RowLayout { required property var modelData; Layout.fillWidth: true; spacing: 8
                                FText { Layout.fillWidth: true; font.pixelSize: 12; textFormat: Text.PlainText
                                    text: modelData.d.who + " · " + modelData.d.from + (modelData.d.to && modelData.d.to !== modelData.d.from ? " → " + modelData.d.to : "") + (modelData.d.note ? " · " + modelData.d.note : "") }
                                Badge { text: Fq.t(modelData.status === "ok" ? "accepted" : modelData.status === "no" ? "declined" : modelData.status === "returned" ? "returned" : "waiting")
                                    tone: modelData.status === "ok" ? Fq.lime : modelData.status === "no" ? Fq.red : Fq.faint }
                                Row { visible: gr.mine; spacing: 10
                                    Link { text: Fq.t("accept"); onClicked: nv.app.postNet("reply", { borrow: modelData.id, status: "ok" }, "", Fq.t("Accepted")) }
                                    Link { text: Fq.t("decline"); tone: Fq.red; onClicked: nv.app.postNet("reply", { borrow: modelData.id, status: "no" }, "", Fq.t("Declined")) }
                                    Link { visible: modelData.status === "ok"; text: Fq.t("returned"); tone: Fq.faint; onClicked: nv.app.postNet("reply", { borrow: modelData.id, status: "returned" }, "", Fq.t("Marked as returned")) } } } }
                    }
                }
            }

            // ── crew pool ──
            Flow { visible: !!nv.anchor && nv.tab === "crew"; Layout.fillWidth: true; spacing: 6
                Chip { text: Fq.t("Everyone"); on: nv.skill === ""; onClicked: nv.skill = "" }
                Repeater { model: Network.SKILLS
                    delegate: Chip { required property var modelData; text: Fq.t(modelData); on: nv.skill === modelData; onClicked: nv.skill = (nv.skill === modelData ? "" : modelData) } } }
            FText { visible: !!nv.anchor && nv.tab === "crew" && nv.crew.length === 0; color: Fq.sub; font.pixelSize: 13; text: Fq.t("Nobody here yet. People add themselves: share this tab with your crew.") }
            GridLayout {
                visible: !!nv.anchor && nv.tab === "crew"; Layout.fillWidth: true; columns: Math.max(1, Math.floor(col.width / 300)); columnSpacing: -1; rowSpacing: -1
                Repeater { model: nv.crew
                    delegate: Rectangle {
                        id: cc
                        required property var modelData
                        readonly property var d: modelData.d
                        Layout.fillWidth: true; Layout.preferredHeight: ccc.implicitHeight + 22; color: Fq.mantle; border.width: Fq.bw; border.color: Fq.line
                        ColumnLayout { id: ccc; x: 14; y: 11; width: parent.width - 28; spacing: 4
                            RowLayout { Layout.fillWidth: true
                                FText { Layout.fillWidth: true; font.pixelSize: 15; font.bold: true; textFormat: Text.PlainText; text: cc.d.name || "" }
                                OwnLinks { mine: nv.mine(cc.modelData); mod: nv.canMod; onEdit: netPopup.openFor("crew", cc.modelData, null); onRemove: nv.askRemove(cc.modelData, cc.d.name) } }
                            Flow { Layout.fillWidth: true; spacing: 4
                                Repeater { model: cc.d.skills || []
                                    delegate: Badge { required property var modelData; text: Fq.t(modelData); tone: Fq.acid } } }
                            FText { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub; font.pixelSize: 12; textFormat: Text.PlainText
                                text: [cc.d.when || "", cc.d.contact || "", cc.d.notes || ""].filter(function (x) { return !!x }).join(" · ") }
                        }
                    }
                }
            }

            // ── press / media contacts (members only) ──
            FText { visible: !!nv.anchor && nv.tab === "media"; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub; font.pixelSize: 12
                text: Fq.t("Members only: only people in the Lisboa calendar see this list, and it never goes into public copies. Add work contacts only, say where each one comes from, and remove anyone who asks.") }
            Flow { visible: !!nv.anchor && nv.tab === "media"; Layout.fillWidth: true; spacing: 6
                Chip { text: Fq.t("Everyone"); on: nv.beat === ""; onClicked: nv.beat = "" }
                Repeater { model: Network.MEDIA_BEATS
                    delegate: Chip { required property var modelData; text: Fq.t(modelData); on: nv.beat === modelData; onClicked: nv.beat = (nv.beat === modelData ? "" : modelData) } } }
            FText { visible: !!nv.anchor && nv.tab === "media" && nv.media.length === 0; color: Fq.sub; font.pixelSize: 13
                text: nv.query || nv.beat ? Fq.t("Nothing matches.") : Fq.t("No press contacts yet. Add journalists, radio hosts and zines who cover the scene.") }
            GridLayout {
                visible: !!nv.anchor && nv.tab === "media"; Layout.fillWidth: true; columns: Math.max(1, Math.floor(col.width / 320)); columnSpacing: -1; rowSpacing: -1
                Repeater { model: nv.tab === "media" ? nv.media : []
                    delegate: Rectangle {
                        id: mc
                        required property var modelData
                        readonly property var d: modelData.d
                        Layout.fillWidth: true; Layout.preferredHeight: mcc.implicitHeight + 22; color: Fq.mantle; border.width: Fq.bw; border.color: Fq.line
                        ColumnLayout { id: mcc; x: 14; y: 11; width: parent.width - 28; spacing: 4
                            RowLayout { Layout.fillWidth: true
                                FText { Layout.fillWidth: true; font.pixelSize: 15; font.bold: true; elide: Text.ElideRight; textFormat: Text.PlainText; text: mc.d.name || "" }
                                OwnLinks { mine: nv.mine(mc.modelData); mod: nv.canMod; onEdit: netPopup.openFor("media", mc.modelData, null); onRemove: nv.askRemove(mc.modelData, mc.d.name) } }
                            FText { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub; font.pixelSize: 12; textFormat: Text.PlainText
                                text: [mc.d.role ? Fq.t(mc.d.role) : "", mc.d.outlet || "", mc.d.city || "", mc.d.lang || ""].filter(function (x) { return !!x }).join(" · ") }
                            Flow { Layout.fillWidth: true; spacing: 4
                                Repeater { model: mc.d.beats || []
                                    delegate: Badge { required property var modelData; text: Fq.t(modelData); tone: Fq.acid } } }
                            FText { visible: !!mc.d.contact; Layout.fillWidth: true; color: Fq.acid; font.pixelSize: 12; textFormat: Text.PlainText; text: mc.d.contact || ""
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: nv.app.copyText(mc.d.contact) } }
                            FText { visible: !!mc.d.notes; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.faint; font.pixelSize: 12; textFormat: Text.PlainText; maximumLineCount: 3; elide: Text.ElideRight; text: mc.d.notes || "" }
                            FText { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.faint; font.pixelSize: 11; textFormat: Text.PlainText; text: Fq.t("Source: %1", [Fq.t(mc.d.source || "—")]) }
                        }
                    }
                }
            }

            // ── ideas for the app (ADR 0022) ──
            FText { visible: !!nv.anchor && nv.tab === "ideas" && nv.ideas.length === 0; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub; font.pixelSize: 13
                text: nv.query ? Fq.t("Nothing matches.") : Fq.t("No ideas yet. What's missing? What gets in your way? Write it in a line.") }
            Repeater {
                model: nv.tab === "ideas" && nv.anchor ? nv.ideas : []
                delegate: Rectangle {
                    id: ic
                    objectName: "idea_" + index
                    required property var modelData
                    required property int index
                    readonly property var d: modelData.d
                    readonly property bool mine: nv.mine(modelData)
                    Layout.fillWidth: true; Layout.preferredHeight: icr.implicitHeight + 22; color: Fq.mantle; border.width: Fq.bw; border.color: Fq.line
                    opacity: modelData.status === "Done" ? 0.6 : 1
                    RowLayout { id: icr; x: 14; y: 11; width: parent.width - 28; spacing: 14
                        // the vote: a big count you can press, again to take it back
                        Rectangle {
                            objectName: "ideaVote"
                            Layout.preferredWidth: 58; Layout.preferredHeight: 58; Layout.alignment: Qt.AlignTop
                            color: ic.modelData.myVote ? Fq.acid : "transparent"; border.width: Fq.bw; border.color: ic.modelData.myVote ? Fq.acid : Fq.line
                            Column { anchors.centerIn: parent; spacing: 0
                                DText { anchors.horizontalCenter: parent.horizontalCenter; text: "▲ " + ic.modelData.votes; size: 22; color: ic.modelData.myVote ? Fq.ink : Fq.text }
                                MText { anchors.horizontalCenter: parent.horizontalCenter; text: ic.modelData.myVote ? Fq.t("voted") : Fq.t("vote"); font.pixelSize: 10; color: ic.modelData.myVote ? Fq.ink : Fq.sub } }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; enabled: ic.modelData.status !== "Done"; onClicked: nv.vote(ic.modelData) }
                        }
                        ColumnLayout { Layout.fillWidth: true; spacing: 4
                            RowLayout { Layout.fillWidth: true; spacing: 8
                                FText { Layout.fillWidth: true; font.pixelSize: 15; font.bold: true; wrapMode: Text.Wrap; textFormat: Text.PlainText; text: ic.d.title || "" }
                                Badge { visible: ic.modelData.status !== "Open"; text: Fq.t(ic.modelData.status === "Planned" ? "planned" : "done"); tone: ic.modelData.status === "Planned" ? Fq.lime : Fq.faint }
                                OwnLinks { mine: ic.mine; mod: nv.canMod; onEdit: netPopup.openFor("idea", ic.modelData, null); onRemove: nv.askRemove(ic.modelData, ic.d.title) } }
                            FText { visible: !!ic.d.text; Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: 13; color: Fq.sub; textFormat: Text.PlainText; text: ic.d.text || "" }
                            RowLayout { visible: nv.canMod; spacing: 14
                                MText { text: Fq.t("organisers:"); font.pixelSize: 11; color: Fq.faint }
                                Repeater { model: Network.IDEA_STATUS
                                    delegate: Link { required property var modelData; visible: modelData !== ic.modelData.status; text: Fq.t(modelData === "Open" ? "reopen" : modelData === "Planned" ? "mark planned" : "mark done"); tone: Fq.faint
                                        onClicked: nv.setStatus(ic.modelData, modelData) } } }
                        }
                    }
                }
            }

            // ── polls ──
            FText { visible: !!nv.anchor && nv.tab === "polls" && nv.polls.length === 0 && nv.avails.length === 0; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub; font.pixelSize: 13
                text: Fq.t("Ask the whole scene: a date for a joint event, a cause for a benefit, a new venue to try. Polls on a single event live in its panel.") }
            Repeater { model: nv.tab === "polls" && nv.anchor ? nv.polls : []
                delegate: PollCard { required property var modelData; app: nv.app; host: nv.anchor; poll: modelData; onEdit: netPopup.openFor("poll", modelData, null) } }
            Repeater { model: nv.tab === "polls" && nv.anchor ? nv.avails : []
                delegate: AvailCard { required property var modelData; app: nv.app; host: nv.anchor; avail: modelData; onEdit: netPopup.openFor("avail", modelData, null) } }
        }
    }
    NetPopup { id: netPopup; app: nv.app }
    ConfirmPopup { id: confirm }
}
