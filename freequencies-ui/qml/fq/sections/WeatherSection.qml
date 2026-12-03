// Weather for the night (any night, indoors too: queues, load-in, turnout). Open-Meteo's hourly
// forecast for the venue's coordinates (Network → Venues) or Lisbon, up to 16 days ahead.
// Heads-ups (rain, wind, heat, cold, storms) are louder for outdoor nights.
import QtQuick
import QtQuick.Layouts
import ".."
import "../lib/weather.js" as Weather
import "../lib/tags.js" as Tags

ColumnLayout {
    id: ws
    property var app
    property var occ                         // the occurrence (its own date)
    property var night
    readonly property var w: occ ? app.weatherOf(occ, night) : null
    readonly property var sum: w && w.sum ? w.sum : null
    readonly property bool outdoor: Weather.isOutdoor(Tags.tagsOf(night), app.venueEntryOf(night))
    readonly property var warns: Weather.warnings(sum)
    readonly property bool future: !!occ && occ.startTime >= app.nowTick + Weather.HORIZON_DAYS * 86400000
    visible: !!occ && (!!w || future)
    Layout.fillWidth: true; spacing: 5
    Sec { label: Fq.t("Weather") + (ws.outdoor ? " · " + Fq.t("outdoor") : "") }
    FText { visible: ws.future; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub; font.pixelSize: 12
        text: Fq.t("The forecast shows up 16 days before the night.") }
    FText { visible: !!ws.w && !ws.sum && !ws.future; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.faint; font.pixelSize: 12; textFormat: Text.PlainText
        text: ws.w && ws.w.error ? Fq.t("No forecast: %1", [ws.w.error]) : Fq.t("Loading the forecast…") }
    RowLayout {
        visible: !!ws.sum; Layout.fillWidth: true; spacing: 10
        FText { text: ws.sum ? ws.sum.kind.icon : ""; font.pixelSize: 26 }
        ColumnLayout { Layout.fillWidth: true; spacing: 1
            FText { Layout.fillWidth: true; font.pixelSize: 14; font.bold: true; textFormat: Text.PlainText
                text: ws.sum ? Fq.t(ws.sum.kind.label) + (ws.sum.tMin !== null ? " · " + (ws.sum.tMin === ws.sum.tMax ? ws.sum.tMin : ws.sum.tMin + "–" + ws.sum.tMax) + "°C" : "") : "" }
            FText { Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: 12; color: Fq.sub; textFormat: Text.PlainText
                text: ws.sum ? [ws.sum.pop !== null ? Fq.t("rain %1%", [ws.sum.pop]) : "", ws.sum.rain ? ws.sum.rain + " mm" : "", ws.sum.wind !== null ? Fq.t("wind %1 km/h", [ws.sum.wind]) : ""].filter(function (x) { return !!x }).join(" · ") : "" }
        }
    }
    Flow {   // hour by hour (every hour up to 8 hours, then every other hour)
        visible: !!ws.sum; Layout.fillWidth: true; spacing: 4
        Repeater {
            model: ws.sum ? ws.sum.hourly.filter(function (h, i, a) { return a.length <= 8 || i % 2 === 0 }).slice(0, 12) : []
            delegate: Rectangle {
                required property var modelData
                width: 44; height: hc.implicitHeight + 8; color: "transparent"; border.width: 1; border.color: Fq.line
                Column { id: hc; anchors.centerIn: parent; spacing: 1
                    FText { anchors.horizontalCenter: parent.horizontalCenter; font.pixelSize: 10; color: Fq.faint; text: Fq.fmtDateTime(new Date(modelData.t), "hh") + "h" }
                    FText { anchors.horizontalCenter: parent.horizontalCenter; font.pixelSize: 14; text: modelData.icon }
                    FText { anchors.horizontalCenter: parent.horizontalCenter; font.pixelSize: 11; text: modelData.temp === null ? "–" : modelData.temp + "°" }
                    FText { anchors.horizontalCenter: parent.horizontalCenter; font.pixelSize: 10; color: (modelData.pop || 0) >= 50 ? Fq.warn : Fq.faint; text: modelData.pop === null ? "" : modelData.pop + "%" }
                }
            }
        }
    }
    Repeater { model: ws.warns
        delegate: FText { required property var modelData; Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: 12; textFormat: Text.PlainText
            color: ws.outdoor ? Fq.warn : Fq.sub; font.bold: ws.outdoor
            text: (ws.outdoor ? "⚠ " : "ℹ ") + Fq.t(modelData.text) + (modelData.arg ? " (" + modelData.arg + ")" : "") + (ws.outdoor && modelData.k === "rain" ? " · " + Fq.t("plan cover or a rain call") : "") } }
    FText { visible: !!ws.sum; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.faint; font.pixelSize: 11
        text: Fq.t("Open-Meteo forecast for %1", [ws.w && ws.w.named ? Fq.t("the venue") : "Lisboa"]) + (ws.w && ws.w.at ? " · " + Fq.t("updated %1", [Fq.fmtDateTime(new Date(ws.w.at), "d MMM hh:mm")]) : "")
              + (ws.w && !ws.w.named ? " · " + Fq.t("add the venue's coordinates in Network → Venues for its exact spot") : "") }
}
