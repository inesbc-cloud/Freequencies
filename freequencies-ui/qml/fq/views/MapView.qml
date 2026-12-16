// Network → Map (ADR 0015): directory venues with coordinates on a plain map with the Tejo for
// orientation, and the nights coming up at each. No tiles and no network (Basecamp has no Qt
// Location); each venue opens in OpenStreetMap. Embedded in NetworkView's column.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import ".."
import "../lib/map.js" as MapLib
import "../lib/nights.js" as Nights
import "../lib/network.js" as Network

ColumnLayout {
    id: mv
    property var app
    property var anchor
    property string me: ""
    property var netPopup
    property int days: 30                     // 7 | 30 | 0 (no nights, only venues)
    property string sel: ""                   // selected venue id
    readonly property var occs: days > 0 ? app.expandEvents(app.freqNights, app.nowTick - 6 * 3600000, app.nowTick + days * 86400000)
                                              .filter(function (o) { return Nights.fieldOf(o, "status") !== "Cancelled" }) : []
    readonly property var r: MapLib.places(mv.anchor ? Network.list(mv.anchor, "venue") : [], occs, function (o) { return Nights.fieldOf(o, "venue") })
    readonly property var cur: r.placed.concat(r.unplaced).filter(function (p) { return p.id === mv.sel })[0] || null
    spacing: 10

    RowLayout { Layout.fillWidth: true; spacing: 6
        FText { text: Fq.t("Nights in the"); color: Fq.faint; font.pixelSize: 12 }
        Repeater { model: [{ v: 7, l: "next 7 days" }, { v: 30, l: "next 30 days" }, { v: 0, l: "venues only" }]
            delegate: Chip { required property var modelData; text: Fq.t(modelData.l); on: mv.days === modelData.v; onClicked: mv.days = modelData.v } }
        Item { Layout.fillWidth: true }
        FText { color: Fq.faint; font.pixelSize: 12; text: Fq.t("%1 on the map · %2 without coordinates", [mv.r.placed.length, mv.r.unplaced.length]) }
    }

    RowLayout { Layout.fillWidth: true; spacing: -1
        Rectangle {
            id: board
            Layout.fillWidth: true; Layout.preferredHeight: 460; color: Fq.mantle; border.width: Fq.bw; border.color: Fq.line; clip: true
            readonly property var view: MapLib.frame(mv.r.placed, width, height, 48)
            readonly property var named: MapLib.labelled(view, mv.r.placed)
            Canvas {
                id: cv
                anchors.fill: parent
                property var v: board.view
                property color grid: Fq.line
                property color water: Fq.surface
                property color bank: Fq.faint
                onVChanged: requestPaint(); onWidthChanged: requestPaint(); onHeightChanged: requestPaint(); onGridChanged: requestPaint()
                onPaint: {
                    var c = getContext("2d"); c.reset()
                    // ruled grid, one line every ~1 km
                    c.strokeStyle = grid; c.lineWidth = 1; c.globalAlpha = 0.5
                    var step = Math.max(24, 0.009 * v.s)
                    for (var x = (width / 2) % step; x < width; x += step) { c.beginPath(); c.moveTo(Math.round(x) + 0.5, 0); c.lineTo(Math.round(x) + 0.5, height); c.stroke() }
                    for (var y = (height / 2) % step; y < height; y += step) { c.beginPath(); c.moveTo(0, Math.round(y) + 0.5); c.lineTo(width, Math.round(y) + 0.5); c.stroke() }
                    c.globalAlpha = 1
                    // the river
                    var n = MapLib.path(v, MapLib.NORTH_BANK), s = MapLib.path(v, MapLib.SOUTH_BANK)
                    c.fillStyle = water; c.beginPath(); c.moveTo(n[0].x, n[0].y)
                    for (var i = 1; i < n.length; i++) c.lineTo(n[i].x, n[i].y)
                    for (var k = 0; k < s.length; k++) c.lineTo(s[k].x, s[k].y)
                    c.closePath(); c.fill()
                    c.strokeStyle = bank; c.lineWidth = 1
                    c.beginPath(); c.moveTo(n[0].x, n[0].y); for (var j = 1; j < n.length; j++) c.lineTo(n[j].x, n[j].y); c.stroke()
                    c.beginPath(); c.moveTo(s[0].x, s[0].y); for (var m = 1; m < s.length; m++) c.lineTo(s[m].x, s[m].y); c.stroke()
                }
            }
            FText { x: 12; y: board.height - 24; color: Fq.faint; font.pixelSize: 11; text: Fq.t("TEJO · rough outline, grid ≈ 1 km") }
            Repeater { model: mv.r.placed
                delegate: Item {
                    id: pin
                    required property var modelData
                    readonly property var p: MapLib.xy(board.view, modelData.lat, modelData.lon)
                    readonly property int n: modelData.nights.length
                    readonly property bool on: mv.sel === modelData.id
                    x: p.x - width / 2; y: p.y - height / 2; z: on ? 3 : n > 0 ? 2 : 1
                    width: Math.min(34, 12 + n * 4); height: width
                    Rectangle { anchors.fill: parent; radius: width / 2; color: pin.n > 0 ? Fq.lime : Fq.ground; border.width: pin.on ? 3 : 1.5; border.color: pin.on ? Fq.text : (pin.n > 0 ? Fq.lime : Fq.sub) }
                    FText { anchors.centerIn: parent; visible: pin.n > 1; text: pin.n; color: Fq.ink; font.pixelSize: 11; font.bold: true }
                    FText { anchors.left: parent.right; anchors.leftMargin: 5; anchors.verticalCenter: parent.verticalCenter
                        visible: pin.on || pinMA.containsMouse || (!!board.named[pin.modelData.id] && !mv.sel)
                        text: pin.modelData.name; color: pin.on ? Fq.text : Fq.sub; font.pixelSize: 12; textFormat: Text.PlainText
                        style: Text.Outline; styleColor: Fq.mantle }
                    MouseArea { id: pinMA; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: mv.sel = (mv.sel === pin.modelData.id ? "" : pin.modelData.id) }
                }
            }
            ColumnLayout {
                visible: mv.r.placed.length === 0; anchors.centerIn: parent; width: Math.min(420, parent.width - 40); spacing: 6
                DText { Layout.alignment: Qt.AlignHCenter; text: Fq.t("NO VENUES ON THE MAP YET"); size: 26 }
                FText { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; color: Fq.sub; font.pixelSize: 13
                    text: Fq.t("Give a venue its coordinates in the directory (Venues → edit). In OpenStreetMap, right-click the spot → Show address, and copy the two numbers.") }
            }
        }
        // the selected venue, or what's coming up
        Rectangle {
            Layout.preferredWidth: Math.min(320, mv.width * 0.36); Layout.preferredHeight: 460; color: Fq.ground; border.width: Fq.bw; border.color: Fq.line
            Flickable { anchors.fill: parent; anchors.margins: 14; clip: true; contentHeight: side.implicitHeight; boundsBehavior: Flickable.StopAtBounds
                ColumnLayout { id: side; width: parent.width; spacing: 6
                    DText { Layout.fillWidth: true; wrapMode: Text.Wrap; size: 24; text: mv.cur ? mv.cur.name.toUpperCase() : Fq.t("COMING UP") }
                    FText { visible: !!mv.cur; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub; font.pixelSize: 12; textFormat: Text.PlainText
                        text: mv.cur ? [mv.cur.area, mv.cur.outdoor === "Yes" ? Fq.t("outdoors") : mv.cur.outdoor === "Partly" ? Fq.t("partly outdoors") : ""].filter(function (x) { return !!x }).join(" · ") : "" }
                    RowLayout { visible: !!mv.cur; spacing: 14
                        Link { visible: !!mv.cur && mv.cur.lat !== null; text: Fq.t("OpenStreetMap ↗"); onClicked: Fq.openLink(MapLib.osm(mv.cur.lat, mv.cur.lon)) }
                        Link { visible: !!mv.cur && mv.cur.lat !== null; text: Fq.t("copy link"); tone: Fq.faint; onClicked: mv.app.copyText(MapLib.osm(mv.cur.lat, mv.cur.lon)) }
                        Link { visible: !!mv.cur && mv.app.isMineOn(mv.anchor, mv.cur.author); text: Fq.t("edit"); tone: Fq.faint
                            onClicked: { var v = Network.list(mv.anchor, "venue").filter(function (x) { return x.id === mv.cur.id })[0]; if (v) mv.netPopup.openFor("venue", v, null) } } }
                    Repeater { model: mv.cur ? mv.cur.nights : mv.r.placed.concat(mv.r.unplaced).filter(function (p) { return p.nights.length > 0 }).reduce(function (a, p) { return a.concat(p.nights) }, []).concat(mv.r.elsewhere).sort(function (a, b) { return a.startTime - b.startTime }).slice(0, 30)
                        delegate: Rectangle {
                            required property var modelData
                            Layout.fillWidth: true; Layout.preferredHeight: nt.implicitHeight + 12; color: nMA.containsMouse ? Fq.surface : "transparent"
                            Rectangle { width: 3; height: parent.height; color: mv.app.bookingColor(String(Nights.fieldOf(modelData, "status")).toLowerCase()) }
                            FText { id: nt; x: 10; y: 6; width: parent.width - 14; wrapMode: Text.Wrap; font.pixelSize: 12; textFormat: Text.PlainText
                                text: Fq.fmtDate(new Date(modelData.startTime), "ddd d MMM") + " · " + (modelData.title || "") + (mv.cur ? "" : (Nights.fieldOf(modelData, "venue") ? " @ " + Nights.fieldOf(modelData, "venue") : "")) }
                            MouseArea { id: nMA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: mv.app.openOccurrence(modelData) }
                        } }
                    FText { visible: mv.days > 0 && (mv.cur ? mv.cur.nights.length === 0 : mv.occs.length === 0); Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.faint; font.pixelSize: 12
                        text: Fq.t("No nights here in this window.") }
                    FText { visible: !mv.cur && mv.r.unplaced.length > 0; Layout.topMargin: 10; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.faint; font.pixelSize: 12
                        text: Fq.t("Not on the map yet (no coordinates):") }
                    Repeater { model: mv.cur ? [] : mv.r.unplaced.slice(0, 12)
                        delegate: Link { required property var modelData; text: modelData.name + (modelData.nights.length ? " (" + modelData.nights.length + ")" : ""); tone: Fq.sub; onClicked: mv.sel = modelData.id } }
                }
            }
        }
    }
}
