// Promo → Asset creator: posts, stories and posters for an event, filled in from its data, with a
// caption to paste alongside. Four short steps (event, template, words, look); words and look fold
// away once the event fills them. Photos and logos stay on your computer; nothing is uploaded.
// Dating the posts is the Campaign planner's job (CampaignView.qml).
// Two sides (ADR 0023): Promoter makes a night's posts; Artist makes your own (tour dates, a show
// you play, a release, out now, a new mix, bookings open, thank you) from your artist name, the
// events you're on the line-up of, and dates you type.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import QtCore
import ".."
import "../.."
import "../lib/promo.js" as Promo
import "../lib/lineup.js" as Lineup
import "../lib/nights.js" as Nights
import "../lib/details.js" as Details

Rectangle {
    id: ps
    objectName: "promoView"
    property var app
    color: Fq.ground

    property string nightId: ""
    property string tpl: "announce"
    property string size: "feed"
    property string lang: Fq.lang          // words on the images: follows the app, switchable here
    property string face: "display"
    property bool whiteText: true
    property bool band: false
    property string ticket: "onsale"
    property string artist: ""
    readonly property string side: app.promoSide
    readonly property bool artistSide: side === "artist"
    property string kind: "ep"             // artist side: single / ep / album / mixtape
    onSideChanged: { if (Promo.sideOf(ps.tpl) !== ps.side) ps.tpl = Promo.orderOf(ps.side)[0]; ps.nightId = ""; ps.noEvent = false; titleIn.text = "" }
    // artist side: the event is used for a show or a thank-you; the other templates are about you
    readonly property bool usesEvent: !artistSide || tpl === "gig" || tpl === "athanks"
    readonly property var myGigs: app.myGigs(now - 7 * 86400000)
    readonly property var myDates: app.datesOf(myGigs).concat(Promo.parseDates(datesIn.text, now))
    property var photos: ({})            // artist name (or "") → file url; kept on this computer (Settings)
    Settings { id: saved; category: "freequencies-promo"; property string logo: ""; property string logoText: ""; property string photos: "{}" }
    Component.onCompleted: { try { ps.photos = JSON.parse(saved.photos) || {} } catch (e) { ps.photos = {} } }
    function setPhoto(key, url) {
        var p = {}; for (var k in ps.photos) p[k] = ps.photos[k]
        if (url) p[key] = url; else delete p[key]
        ps.photos = p; saved.photos = JSON.stringify(p)
    }
    // A chosen photo goes through freequencies_core 0.6.0+ (ADR 0022): copied into Freequencies'
    // own folder as a JPEG the view can always show and save (HEIC and huge files included).
    function usePhoto(url) {
        var key = ps.photoKey
        if (!ps.app.canImportImages) { ps.setPhoto(key, url); return }
        ps.app.callVia("freequencies_core", "importImage", [ps.urlPath(url)], function (r) {
            var res = ps.app.j(r, {})
            if (res && res.ok && res.path) ps.setPhoto(key, "file://" + res.path)
            else { ps.setPhoto(key, url); ps.app.notify(Fq.t("Couldn't prepare this photo: %1. Try a JPEG or PNG.", [res && res.error ? res.error : "?"]), true) }
        })
    }

    readonly property double now: app.nowTick
    // every calendar's events (not public listings, not the public copies of our own); an event is optional: the fields below work on their own
    readonly property var nights: app.events.filter(function (n) { return n.calendarId !== "fq-listings" && String(n.id).indexOf("pub-") !== 0 && n.startTime > now - 7 * 86400000 })
                                    .sort(function (a, b) { return a.startTime - b.startTime })
    property bool noEvent: false
    readonly property var night: noEvent ? null : ((nightId ? app.eventById(nightId) : null) || (artistSide ? (myGigs.length ? myGigs[0] : null) : (nights.length ? nights[0] : null)))
    readonly property var eventNight: usesEvent ? night : null
    readonly property var times: dateIn.text.trim() ? Details.timesOf(dateIn.text, startIn.text || "22:00", endIn.text) : null
    readonly property var manualLineup: Details.parseLineup(lineupIn.text).map(function (n) { return { name: n, set: "" } })
    readonly property var lineup: manualLineup.length ? manualLineup : night ? Lineup.lineupOf(night).filter(function (b) { return b.status !== "cancelled" })
                                          .map(function (b) { return { name: app.kithName(b), set: b.set } }) : []
    readonly property string curArtist: artist !== "" ? artist : (lineup.length ? lineup[0].name : "")
    readonly property var det: night ? Details.detailsOf(night) : ({})
    readonly property var artistF: ({
        me: app.artistName, title: titleIn.text !== "" ? titleIn.text : (eventNight ? eventNight.title : ""), kind: kind, dates: tpl === "booking" ? Promo.parseDates(datesIn.text, now) : myDates, lang: lang, extra: extraIn.text,
        venue: venueIn.text.trim() !== "" ? venueIn.text.trim() : (eventNight ? (Nights.fieldOf(eventNight, "venue") || eventNight.location || "") : ""),
        start: times && !times.error ? times.start : (eventNight ? eventNight.startTime : undefined), end: times && !times.error ? times.end : (eventNight ? eventNight.endTime : undefined) })
    readonly property var filled: artistSide ? Promo.fill(tpl, artistF) : Promo.fill(tpl, {
        title: titleIn.text !== "" ? titleIn.text : (night ? night.title : ""), venue: venueIn.text.trim() !== "" ? venueIn.text.trim() : (night ? (Nights.fieldOf(night, "venue") || night.location || "") : ""),
        start: times && !times.error ? times.start : (night ? night.startTime : undefined), end: times && !times.error ? times.end : (night ? night.endTime : undefined), lineup: lineup,
        artist: curArtist, extra: extraIn.text, ticket: ticket, price: priceIn.text !== "" ? priceIn.text : Details.priceLabel(det), lang: lang, now: now })
    readonly property string photoKey: artistSide ? "me:" + app.artistName : tpl === "artist" ? curArtist : ""

    function save(path) {
        canvas.grabToImage(function (res) {
            var ok = res.saveToFile(path)
            app.notify(ok ? Fq.t("Saved ") + path.split("/").pop() : Fq.t("Couldn't save the image there."), !ok)
        }, Qt.size(canvas.width, canvas.height))
    }
    // all artist cards into one folder, one after another (each needs a frame to draw)
    property var batch: []
    property string batchDir: ""
    Timer {
        id: batchTimer; interval: 350; repeat: false
        onTriggered: {
            if (!ps.batch.length) { ps.artist = ""; ps.app.notify(Fq.t("Artist cards saved in ") + ps.batchDir.split("/").pop()); return }
            var name = ps.batch[0]
            if (ps.artist !== name) { ps.artist = name; batchTimer.restart(); return }
            canvas.grabToImage(function (res) {
                res.saveToFile(ps.batchDir + "/" + Promo.fileName("artist", ps.night ? ps.night.title : "", name, ps.size))
                ps.batch = ps.batch.slice(1); batchTimer.restart()
            }, Qt.size(canvas.width, canvas.height))
        }
    }
    function urlPath(u) { return decodeURIComponent(String(u).replace(/^file:\/\//, "")) }

    // From the Artist kit: the Bookings open image with your free days typed in.
    function openFreeDates(lines) {
        if (app.promoSide !== "artist") app.setPromoSide("artist")
        tpl = "booking"; datesIn.text = lines.join("\n")
    }
    // Open it from the campaign planner: this event, this template (and artist).
    function openFor(nid, t, who) {
        if (t && Promo.TEMPLATES[t] && Promo.sideOf(t) !== app.promoSide) app.setPromoSide(Promo.sideOf(t))
        noEvent = false; nightId = nid || ""; artist = who || ""; titleIn.text = ""
        if (t && Promo.TEMPLATES[t]) tpl = t
    }
    readonly property string captionText: artistSide ? Promo.caption(tpl, artistF) : Promo.caption(tpl, {
        title: titleIn.text !== "" ? titleIn.text : (night ? night.title : ""), venue: venueIn.text.trim() || (night ? (Nights.fieldOf(night, "venue") || night.location || "") : ""),
        start: times && !times.error ? times.start : (night ? night.startTime : undefined), end: times && !times.error ? times.end : (night ? night.endTime : undefined),
        lineup: lineup, artist: curArtist, extra: extraIn.text, ticket: ticket, price: priceIn.text !== "" ? priceIn.text : Details.priceLabel(det), lang: lang })
    function saveOne() {
        saveDialog.currentFile = "file://" + StandardPaths.writableLocation(StandardPaths.DownloadLocation).toString().replace(/^file:\/\//, "") + "/" + (ps.artistSide ? Promo.fileName(ps.tpl, ps.artistF.title, ps.app.artistName, ps.size)
                                                                                                                : Promo.fileName(ps.tpl, titleIn.text || (ps.night ? ps.night.title : ""), ps.curArtist, ps.size))
        saveDialog.open()
    }

    RowLayout {
        anchors.fill: parent; anchors.margins: Fq.s5; spacing: Fq.s5

        // ── the image, with what to do with it underneath ──
        ColumnLayout {
            Layout.fillWidth: true; Layout.fillHeight: true; spacing: Fq.s3
            Item {
                id: stage
                Layout.fillWidth: true; Layout.fillHeight: true
                readonly property real k: Math.min(width / canvas.width, height / canvas.height)
                Item {
                    width: canvas.width * stage.k; height: canvas.height * stage.k; anchors.centerIn: parent
                    PromoCanvas {
                        id: canvas
                        objectName: "promoCanvas"
                        transformOrigin: Item.TopLeft; scale: stage.k
                        width: Promo.SIZES[ps.size].w; height: Promo.SIZES[ps.size].h
                        tpl: ps.tpl; f: ps.filled; whiteText: ps.whiteText; band: ps.band; face: ps.face
                        photo: ps.photos[ps.photoKey] || ""
                        logo: saved.logo; logoText: saved.logoText
                        onPhotoFailed: ps.app.notify(Fq.t("This photo can't be shown here. Try a JPEG or PNG (iPhone HEIC photos need Freequencies core 0.6.0)."), true)
                    }
                }
            }
            RowLayout {   // format and download, right under the picture
                Layout.alignment: Qt.AlignHCenter; spacing: Fq.s2
                Repeater { model: Promo.SIZE_ORDER
                    delegate: Chip { required property var modelData; text: Fq.t(Promo.SIZES[modelData].label); on: ps.size === modelData; onClicked: ps.size = modelData } }
                Item { implicitWidth: Fq.s3 }
                FqButton { objectName: "promoSave"; text: Fq.t("Download PNG"); primary: true; enabled: !batchTimer.running; onClicked: ps.saveOne() }
                FqButton { visible: !ps.artistSide && ps.tpl === "artist" && ps.lineup.length > 1; enabled: !batchTimer.running
                    text: batchTimer.running ? Fq.t("Saving ") + ps.batch.length + Fq.t(" left…") : Fq.t("All %1 cards", [ps.lineup.length]); onClicked: folderDialog.open() }
            }
        }

        // ── four short steps ──
        Rectangle {
            Layout.preferredWidth: 420; Layout.fillHeight: true; color: Fq.mantle; border.width: 1; border.color: Fq.line
            Flickable {
                anchors.fill: parent; anchors.margins: Fq.s4; clip: true
                contentWidth: width; contentHeight: ctl.implicitHeight + 10
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar {}
                ColumnLayout {
                    id: ctl
                    width: parent.width - 8; spacing: Fq.s1

                    SideSwitch { app: ps.app; Layout.fillWidth: true; Layout.bottomMargin: Fq.s2 }
                    FText { visible: ps.artistSide; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.faint; font.pixelSize: Fq.fsSmall
                        text: Fq.t("For your own news as an artist: tour dates, a show you're playing, a release. Your dates come from the events you're on the line-up of, plus any you type.") }

                    Fold {
                        visible: ps.artistSide
                        step: "01"; label: Fq.t("You"); open: true
                        summary: ps.app.artistName
                        Label_ { text: Fq.t("Your artist name (kept for next time)") }
                        Field { objectName: "artistName"; Layout.fillWidth: true; text: ps.app.artistName; placeholderText: Fq.t("e.g. DJ Um"); onEditingFinished: ps.app.setArtistName(text.trim()) }
                        Label_ { visible: ps.usesEvent; text: Fq.t("The show") }
                        Flow { visible: ps.usesEvent; Layout.fillWidth: true; spacing: 6
                            Repeater { model: ps.myGigs.slice(0, 8)
                                delegate: Chip { required property int index; readonly property var n: ps.myGigs[index]
                                    text: Fq.fmtDate(new Date(n.startTime), "dd.MM") + "  " + (n.title || "").slice(0, 24); on: !!ps.night && ps.night.id === n.id
                                    onClicked: { ps.noEvent = false; ps.nightId = n.id; titleIn.text = "" } } }
                            Chip { text: Fq.t("None, I'll type it"); on: ps.noEvent || !ps.night; onClicked: ps.noEvent = !ps.noEvent } }
                        MText { visible: ps.usesEvent && !ps.myGigs.length; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.faint
                            text: Fq.t("No upcoming events with %1 on the line-up. Type the show below.", [ps.app.artistName || Fq.t("your name")]) }
                    }

                    Fold {
                        visible: !ps.artistSide
                        step: "01"; label: Fq.t("Event"); open: true
                        summary: ps.night ? Fq.fmtDate(new Date(ps.night.startTime), "dd.MM") + " " + ps.night.title : Fq.t("typed by hand")
                        Flow { Layout.fillWidth: true; spacing: 6
                            Repeater { model: ps.nights.slice(0, 8)
                                delegate: Chip { required property int index; readonly property var n: ps.nights[index]
                                    text: Fq.fmtDate(new Date(n.startTime), "dd.MM") + "  " + (n.title || "").slice(0, 24); on: !!ps.night && ps.night.id === n.id
                                    onClicked: { ps.noEvent = false; ps.nightId = n.id; ps.artist = ""; titleIn.text = "" } } }
                            Chip { text: Fq.t("None, I'll type it"); on: ps.noEvent; onClicked: ps.noEvent = !ps.noEvent } }
                    }

                    Fold {
                        step: "02"; label: Fq.t("Template"); open: true
                        summary: Fq.t(Promo.TEMPLATES[ps.tpl].label)
                        Flow { Layout.fillWidth: true; spacing: 6
                            Repeater { model: Promo.orderOf(ps.side)
                                delegate: Chip { required property var modelData; text: Fq.t(Promo.TEMPLATES[modelData].label); on: ps.tpl === modelData; onClicked: ps.tpl = modelData } } }
                        FText { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.faint; font.pixelSize: Fq.fsSmall; text: Fq.t(Promo.TEMPLATES[ps.tpl].blurb) }
                        ColumnLayout {
                            visible: !ps.artistSide && ps.tpl === "artist"; Layout.fillWidth: true; spacing: 6
                            Label_ { text: Fq.t("Artist") }
                            Flow { Layout.fillWidth: true; spacing: 6
                                Repeater { model: ps.lineup
                                    delegate: Chip { required property var modelData; text: modelData.name; on: ps.curArtist === modelData.name; onClicked: ps.artist = modelData.name } } }
                            Field { Layout.fillWidth: true; placeholderText: Fq.t("Or type an artist name"); onTextEdited: ps.artist = text }
                        }
                        Flow {
                            visible: ps.tpl === "release" || ps.tpl === "outnow"; Layout.fillWidth: true; spacing: 6
                            Chip { text: Fq.t("Single"); on: ps.kind === "single"; onClicked: ps.kind = "single" }
                            Chip { text: "EP"; on: ps.kind === "ep"; onClicked: ps.kind = "ep" }
                            Chip { text: Fq.t("Album"); on: ps.kind === "album"; onClicked: ps.kind = "album" }
                            Chip { text: Fq.t("Mixtape"); on: ps.kind === "mixtape"; onClicked: ps.kind = "mixtape" } }
                        ColumnLayout {
                            visible: ps.tpl === "tour" || ps.tpl === "booking"; Layout.fillWidth: true; spacing: 4
                            Label_ { text: ps.tpl === "booking" ? Fq.t("Free dates, one per line") : Fq.t("Dates") }
                            Repeater { model: ps.app.datesOf(ps.myGigs)
                                delegate: MText { required property var modelData; visible: ps.tpl === "tour"; Layout.fillWidth: true; elide: Text.ElideRight; color: Fq.sub
                                    text: Fq.fmtDate(new Date(modelData.start), "dd.MM") + "  " + [modelData.venue, modelData.title].filter(function (x) { return !!x }).join(" · ") } }
                            TextArea {
                                id: datesIn; objectName: "datesIn"; Layout.fillWidth: true; Layout.preferredHeight: 84; wrapMode: TextEdit.Wrap
                                color: Fq.text; placeholderTextColor: Fq.faint; font.pixelSize: 13; font.family: Fq.body; selectByMouse: true
                                placeholderText: Fq.t("One per line, e.g.\n28/01 Lisboa, Desterro\n05/02 Porto, Maus Hábitos")
                                background: Rectangle { color: Fq.mantle; border.width: 1; border.color: datesIn.activeFocus ? Fq.lime : Fq.rule } }
                            MText { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.faint
                                text: ps.tpl === "tour" ? Fq.t("Events with you on the line-up come in by themselves; add the rest here.") : Fq.t("Only the dates you type here.") }
                        }
                        Flow {
                            visible: ps.tpl === "tickets"; Layout.fillWidth: true; spacing: 6
                            Chip { text: Fq.t("On sale"); on: ps.ticket === "onsale"; onClicked: ps.ticket = "onsale" }
                            Chip { text: Fq.t("Last tickets"); on: ps.ticket === "last"; onClicked: ps.ticket = "last" }
                            Chip { text: Fq.t("Sold out"); on: ps.ticket === "soldout"; onClicked: ps.ticket = "soldout" }
                            Chip { text: Fq.t("Free entry"); on: ps.ticket === "free"; onClicked: ps.ticket = "free" } }
                    }

                    Fold {
                        id: wordsFold
                        step: "03"; label: Fq.t("Words")
                        // filled in from the event: folded until you want to change something
                        open: ps.artistSide ? !ps.eventNight : (ps.noEvent || !ps.night)
                        summary: ps.eventNight && !ps.noEvent ? Fq.t("from the event") : ""
                        Label_ { text: !ps.artistSide ? Fq.t("Name of the event") : ps.tpl === "release" || ps.tpl === "outnow" ? Fq.t("Title of the release")
                                     : ps.tpl === "mix" ? Fq.t("Name of the mix or show") : ps.tpl === "tour" ? Fq.t("Name of the tour (optional)") : Fq.t("Name of the night") }
                        Field { id: titleIn; objectName: "promoTitle"; Layout.fillWidth: true; placeholderText: ps.eventNight ? ps.eventNight.title : ps.artistSide ? Fq.t("Type it here") : Fq.t("What's the event called?") }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 8
                            visible: !ps.artistSide || ps.tpl === "gig" || ps.tpl === "release" || ps.tpl === "athanks"
                            ColumnLayout { Layout.fillWidth: true; spacing: 4; Label_ { text: ps.tpl === "release" ? Fq.t("Release date") : Fq.t("Date") }
                                Field { id: dateIn; objectName: "promoDate"; Layout.fillWidth: true; placeholderText: ps.night ? Fq.fmtDate(new Date(ps.night.startTime), "dd/MM/yyyy") : "17/12/2026" } }
                            ColumnLayout { visible: ps.tpl !== "release"; spacing: 4; Label_ { text: Fq.t("Starts") } Field { id: startIn; Layout.preferredWidth: 76; placeholderText: ps.night ? Fq.fmtTime(new Date(ps.night.startTime), "hh:mm") : "22:00" } }
                            ColumnLayout { visible: ps.tpl !== "release"; spacing: 4; Label_ { text: Fq.t("Ends") } Field { id: endIn; Layout.preferredWidth: 76; placeholderText: ps.night ? Fq.fmtTime(new Date(ps.night.endTime), "hh:mm") : "04:00" } }
                        }
                        FText { visible: !!ps.times && !!ps.times.error; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.warn; font.pixelSize: Fq.fsSmall; text: ps.times && ps.times.error ? Fq.t(ps.times.error) : "" }
                        Label_ { visible: !ps.artistSide || ps.usesEvent; text: Fq.t("Venue") }
                        Field { id: venueIn; visible: !ps.artistSide || ps.usesEvent; Layout.fillWidth: true; placeholderText: ps.night ? (Nights.fieldOf(ps.night, "venue") || ps.night.location || Fq.t("Where it happens")) : Fq.t("Where it happens") }
                        Label_ { visible: !ps.artistSide; text: Fq.t("Line-up") }
                        Field { id: lineupIn; visible: !ps.artistSide; Layout.fillWidth: true; placeholderText: ps.lineup.length && !ps.manualLineup.length ? ps.lineup.map(function (b) { return b.name }).join(", ") : Fq.t("Names, separated by commas (optional)") }
                        Label_ { visible: ps.tpl === "tickets"; text: Fq.t("Price") }
                        Field { id: priceIn; visible: ps.tpl === "tickets"; Layout.fillWidth: true; placeholderText: Details.priceLabel(ps.det) || Fq.t("Price, e.g. 8 EUR at the door") }
                        Label_ { text: Fq.t("Extra line (optional)") }
                        Field { id: extraIn; Layout.fillWidth: true
                            placeholderText: ps.tpl === "thanks" || ps.tpl === "athanks" ? Fq.t("e.g. see you in January")
                                           : ps.tpl === "release" || ps.tpl === "outnow" ? Fq.t("e.g. on Bandcamp and Spotify, label name")
                                           : ps.tpl === "mix" ? Fq.t("e.g. for Rádio Quântica, link in bio")
                                           : ps.tpl === "booking" ? Fq.t("e.g. bookings@yourname.com")
                                           : ps.tpl === "tour" ? Fq.t("e.g. tickets at the link in bio") : Fq.t("e.g. live from the studio") }
                    }

                    Fold {
                        step: "04"; label: Fq.t("Look"); open: false
                        summary: [ps.whiteText ? Fq.t("White text") : Fq.t("Black text"), ps.face === "display" ? "Bebas" : ps.face === "grotesk" ? "Grotesk" : "Mono",
                                  ps.lang.toUpperCase(), ps.photos[ps.photoKey] ? Fq.t("photo") : "", saved.logo || saved.logoText ? Fq.t("logo") : ""].filter(function (x) { return !!x }).join(" · ")
                        Rectangle {   // photo: stays on this computer
                            Layout.fillWidth: true; Layout.preferredHeight: 64; color: phm.containsMouse ? Fq.surface : "transparent"; border.width: 1; border.color: Fq.rule
                            Column { anchors.centerIn: parent; spacing: 2
                                FText { anchors.horizontalCenter: parent.horizontalCenter; text: ps.photos[ps.photoKey] ? Fq.t("Change photo") : (ps.artistSide ? Fq.t("Choose a photo of you") : ps.tpl === "artist" ? Fq.t("Choose a photo of ") + (ps.curArtist || Fq.t("the artist")) : Fq.t("Choose photo")); font.weight: Font.Medium }
                                MText { anchors.horizontalCenter: parent.horizontalCenter; text: Fq.t("It stays on your computer."); color: Fq.faint } }
                            MouseArea { id: phm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: photoDialog.open() }
                        }
                        Link { visible: !!ps.photos[ps.photoKey]; text: Fq.t("remove photo"); tone: Fq.red
                            onClicked: ps.setPhoto(ps.photoKey, "") }
                        Label_ { text: Fq.t("Your logo (kept for next time)") }
                        RowLayout { Layout.fillWidth: true; spacing: 8
                            FqButton { text: saved.logo ? Fq.t("Change logo") : Fq.t("Upload logo"); onClicked: logoDialog.open() }
                            Link { visible: saved.logo !== ""; text: Fq.t("remove"); tone: Fq.red; onClicked: saved.logo = "" }
                            Field { Layout.fillWidth: true; visible: saved.logo === ""; placeholderText: Fq.t("or a name, e.g. FREEQUENCIES"); text: saved.logoText; onTextEdited: saved.logoText = text } }
                        Label_ { text: Fq.t("Text") }
                        Flow { Layout.fillWidth: true; spacing: 6
                            Chip { text: Fq.t("White text"); on: ps.whiteText; onClicked: ps.whiteText = true }
                            Chip { text: Fq.t("Black text"); on: !ps.whiteText; onClicked: ps.whiteText = false }
                            Chip { text: Fq.t("Solid band"); on: ps.band; accent: Fq.signal; onClicked: ps.band = !ps.band } }
                        Flow { Layout.fillWidth: true; spacing: 6
                            Chip { text: "Bebas"; on: ps.face === "display"; onClicked: ps.face = "display" }
                            Chip { text: "Grotesk"; on: ps.face === "grotesk"; onClicked: ps.face = "grotesk" }
                            Chip { text: "Mono"; on: ps.face === "mono"; onClicked: ps.face = "mono" } }
                        Label_ { text: Fq.t("Language on the image") }
                        Flow { Layout.fillWidth: true; spacing: 6
                            Chip { text: "EN"; on: ps.lang === "en"; onClicked: ps.lang = "en" }
                            Chip { text: "PT"; on: ps.lang === "pt"; onClicked: ps.lang = "pt" } }
                    }

                    Fold {
                        label: Fq.t("Caption"); open: true
                        summary: ps.captionText.split("\n")[0]
                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: capT.implicitHeight + 20; color: Fq.ground; border.width: 1; border.color: Fq.line
                            FText { id: capT; x: 10; y: 10; width: parent.width - 20; wrapMode: Text.Wrap; color: Fq.sub; font.pixelSize: Fq.fsSmall; text: ps.captionText }
                        }
                        RowLayout { Layout.fillWidth: true
                            MText { Layout.fillWidth: true; text: Fq.t("In the image's language. Edit it after pasting."); color: Fq.faint; wrapMode: Text.Wrap }
                            FqButton { objectName: "copyCaption"; text: Fq.t("Copy caption"); onClicked: ps.app.copyText(ps.captionText, Fq.t("Caption copied")) } }
                    }
                }
            }
        }
    }

    FileDialog { id: photoDialog; title: Fq.t("Choose a photo"); nameFilters: [Fq.t("Images (*.png *.jpg *.jpeg *.webp *.heic)")]
        onAccepted: ps.usePhoto(String(selectedFile)) }
    FileDialog { id: logoDialog; title: Fq.t("Choose your logo (a PNG with a transparent background works best)"); nameFilters: [Fq.t("Images (*.png *.svg *.jpg *.jpeg *.webp)")]
        onAccepted: saved.logo = String(selectedFile) }
    FileDialog { id: saveDialog; title: Fq.t("Save the image"); fileMode: FileDialog.SaveFile; nameFilters: [Fq.t("PNG image (*.png)")]
        onAccepted: { var p = ps.urlPath(selectedFile); if (!/\.png$/i.test(p)) p += ".png"; ps.save(p) } }
    FolderDialog { id: folderDialog; title: Fq.t("Where should the artist cards go?")
        onAccepted: { ps.batchDir = ps.urlPath(selectedFolder); ps.batch = ps.lineup.map(function (b) { return b.name }); ps.artist = ""; batchTimer.restart() } }
}
