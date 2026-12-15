// Home: what needs you today, and what's coming up. The first thing you see.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import ".."
import "../lib/home.js" as Home
import "../lib/nights.js" as Nights
import "../lib/production.js" as Production
import "../lib/details.js" as Details
import "../lib/listings.js" as Listings

Rectangle {
    id: hv
    objectName: "homeView"
    property var app
    color: Fq.ground
    SkinDeco { anchors.fill: parent; strength: 0.6 }
    readonly property double now: app.nowTick
    readonly property var occs: app.expandEvents(app.freqNights, now - 86400000, now + 60 * 86400000)
    readonly property var items: Home.attention(occs, app.fundingAnchor, now, Fq.t, app.freqNights)
    readonly property var soon: Home.upcoming(occs, now, 21)
    readonly property var st: Home.stats(occs, now)
    readonly property var elsewhere: app.listingEvents.filter(function (e) { return e.startTime >= now - 3600000 && e.startTime <= now + 7 * 86400000 }).sort(function (a, b) { return a.startTime - b.startTime }).slice(0, 8)
    function toneColor(t) { return t === "red" ? Fq.red : t === "warn" ? Fq.warn : Fq.signal }

    Flickable {
        anchors.fill: parent; anchors.margins: 20
        clip: true; contentWidth: width; contentHeight: col.implicitHeight + 20
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}
        ColumnLayout {
            id: col
            width: Math.min(parent.width - 12, 1280); x: (parent.width - width) / 2; spacing: Fq.s5   // centred on wide screens

            RowLayout {
                Layout.fillWidth: true; spacing: 12
                ColumnLayout {
                    spacing: -4
                    MText { text: Fq.fmtDate(new Date(hv.now), "dddd d MMMM"); caps: true; color: Fq.faint }
                    DText { text: hv.items.length ? hv.items.length + (hv.items.length === 1 ? Fq.t(" THING NEEDS YOU") : Fq.t(" THINGS NEED YOU")) : Fq.t("ALL CALM"); size: 48; color: Fq.text }
                }
                Item { Layout.fillWidth: true }
            }

            // a fresh install: Freequencies is invite-only (ADR 0017)
            Rectangle {
                visible: hv.app.freqCals.length === 0
                Layout.fillWidth: true; implicitHeight: wl.implicitHeight + 32; color: Fq.mantle; border.width: 1; border.color: Fq.lime
                RowLayout { id: wl; x: 16; width: parent.width - 32; anchors.verticalCenter: parent.verticalCenter; spacing: 12
                    FText { Layout.fillWidth: true; wrapMode: Text.WordWrap; font.pixelSize: 13
                        text: Fq.t("Freequencies is invite-only. Got an invite from your collective? Paste it here.") }
                    FqButton { text: Fq.t("Join with an invite"); primary: true; onClicked: hv.app.dlgJoin.open() } }
            }

            // numbers
            GridLayout {
                Layout.fillWidth: true; columns: Math.max(2, Math.min(4, Math.floor(col.width / 220))); columnSpacing: -1; rowSpacing: -1
                Repeater {
                    model: [{ n: hv.st.next30, l: Fq.t("events in the next 30 days") }, { n: hv.st.confirmed, l: Fq.t("confirmed") },
                            { n: hv.st.holds, l: Fq.t("still on hold") }, { n: hv.app.fundingAnchor ? hv.items.filter(function (x) { return !!x.link }).length : 0, l: Fq.t("funding calls closing soon") }]
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true; Layout.preferredHeight: 92; color: "transparent"; border.width: 1; border.color: Fq.line
                        Column { x: Fq.s4; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                            DText { text: String(modelData.n); size: 44; color: modelData.n > 0 ? Fq.text : Fq.faint }
                            MText { text: modelData.l; caps: true; color: Fq.faint } }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true; spacing: Fq.s6
                // needs attention
                ColumnLayout {
                    Layout.fillWidth: true; Layout.preferredWidth: 3; Layout.alignment: Qt.AlignTop; spacing: 0
                    Sec { label: Fq.t("Needs attention") }
                    FText { visible: hv.items.length === 0; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub; Layout.topMargin: Fq.s3
                        text: Fq.t("Nothing overdue, no holds about to slip. Plan the next one: + Event, then Production.") }
                    Repeater {
                        model: hv.items.slice(0, 24)
                        delegate: Rectangle {
                            id: at
                            required property var modelData
                            Layout.fillWidth: true; Layout.preferredHeight: atc.implicitHeight + 24
                            color: atMA.containsMouse ? Fq.surface : "transparent"
                            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Fq.line }
                            Rectangle { x: 8; y: 18; width: 6; height: 6; color: hv.toneColor(at.modelData.tone) }
                            MouseArea { id: atMA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (at.modelData.link) Qt.openUrlExternally(at.modelData.link)
                                    else if (at.modelData.prod) hv.app.openProduction(at.modelData.occ)
                                    else hv.app.openOccurrence(at.modelData.occ)
                                } }
                            ColumnLayout {
                                id: atc
                                x: 28; y: 12; width: parent.width - 40; spacing: 2
                                RowLayout {
                                    Layout.fillWidth: true
                                    FText { Layout.fillWidth: true; elide: Text.ElideRight; font.pixelSize: Fq.fsBody; font.weight: Font.Medium; textFormat: Text.PlainText; text: at.modelData.text }
                                    MText { visible: !!at.modelData.when; color: Fq.faint
                                        text: at.modelData.when ? Fq.fmtDate(new Date(at.modelData.when), "ddd d MMM") : "" }
                                }
                                FText { visible: at.modelData.sub !== ""; Layout.fillWidth: true; elide: Text.ElideRight; color: Fq.faint; font.pixelSize: Fq.fsSmall; textFormat: Text.PlainText; text: at.modelData.sub }
                            }
                        }
                    }
                }
                // coming up
                ColumnLayout {
                    Layout.fillWidth: true; Layout.preferredWidth: 2; Layout.alignment: Qt.AlignTop; spacing: 0
                    Sec { label: Fq.t("Coming up (3 weeks)") }
                    FText { visible: hv.soon.length === 0; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub; Layout.topMargin: Fq.s3; text: Fq.t("No events in the next three weeks.") }
                    Repeater {
                        model: hv.soon
                        delegate: Rectangle {
                            id: up
                            required property var modelData
                            readonly property var master: hv.app.eventById(modelData.seriesId || modelData.id) || modelData
                            readonly property var plan: Production.planOf(master)
                            readonly property var prog: plan ? Production.progress(master, plan) : null
                            Layout.fillWidth: true; Layout.preferredHeight: upr.implicitHeight + 28
                            color: upMA.containsMouse ? Fq.surface : "transparent"
                            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Fq.line }
                            Rectangle { x: 0; y: 14; width: 2; height: parent.height - 28; color: hv.app.evColor(up.modelData) }
                            MouseArea { id: upMA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: hv.app.openOccurrence(up.modelData) }
                            RowLayout {
                                id: upr
                                x: 16; y: 14; width: parent.width - 28; spacing: Fq.s4
                                DText { text: Fq.fmtDate(new Date(up.modelData.startTime), "dd.MM"); size: 34; Layout.alignment: Qt.AlignTop; Layout.topMargin: -4 }
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 1
                                    FText { Layout.fillWidth: true; elide: Text.ElideRight; font.pixelSize: Fq.fsLead; font.weight: Font.Medium; textFormat: Text.PlainText; text: up.modelData.title || Fq.t("(untitled)") }
                                    MText { Layout.fillWidth: true; elide: Text.ElideRight; color: Fq.faint; textFormat: Text.PlainText
                                        text: [Fq.fmtDate(new Date(up.modelData.startTime), "ddd") + " " + Fq.fmtTime(new Date(up.modelData.startTime), "hh:mm"),
                                               Nights.fieldOf(up.modelData, "venue"), Fq.t(Nights.fieldOf(up.modelData, "status")), Details.summary(Details.detailsOf(up.master), Fq.t)].filter(function (x) { return !!x }).join(" · ") }
                                    RowLayout {
                                        Layout.fillWidth: true; spacing: 8; Layout.topMargin: 3
                                        Rectangle { visible: !!up.prog && up.prog.total > 0; Layout.preferredWidth: 90; Layout.preferredHeight: 2; color: Fq.rule
                                            Rectangle { height: parent.height; width: up.prog && up.prog.total ? parent.width * up.prog.done / up.prog.total : 0; color: Fq.lime } }
                                        Link { text: up.plan ? Fq.t("production ") + up.prog.done + "/" + up.prog.total : Fq.t("plan it →"); tone: up.plan ? Fq.sub : Fq.acid
                                            onClicked: hv.app.openProduction(up.master) }
                                    }
                                }
                            }
                        }
                    }
                    // elsewhere in Lisbon: public listings this week (pink)
                    Sec { visible: hv.elsewhere.length > 0; label: Fq.t("Elsewhere in Lisbon (7 days)"); Layout.topMargin: Fq.s6 }
                    Repeater {
                        model: hv.elsewhere
                        delegate: Rectangle {
                            id: el
                            required property int index
                            readonly property var e: hv.elsewhere[index]
                            Layout.fillWidth: true; Layout.preferredHeight: elr.implicitHeight + 18
                            color: elMA.containsMouse ? Fq.surface : "transparent"
                            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Fq.line }
                            MouseArea { id: elMA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: hv.app.openNight(el.e) }
                            RowLayout {
                                id: elr
                                x: 0; y: 9; width: parent.width - 8; spacing: Fq.s3
                                MText { text: Fq.fmtDate(new Date(el.e.startTime), "ddd d") + " " + Fq.fmtTime(new Date(el.e.startTime), "hh:mm"); color: Fq.listing; Layout.preferredWidth: 96 }
                                FText { Layout.fillWidth: true; elide: Text.ElideRight; color: Fq.sub; textFormat: Text.PlainText
                                    text: (el.e.title || "") + (Listings.venueOf(el.e) ? "  ·  " + Listings.venueOf(el.e) : "") }
                            }
                        }
                    }
                }
            }
        }
    }
}
