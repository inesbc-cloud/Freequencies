// The event's plan (ADR 0018): where it stands, and the way into it. The plan itself (timeline,
// team, venue checks, run of show, risks, debrief) opens full width; this event's line-up, crew,
// budget and the rest stay here in the event.
import QtQuick
import QtQuick.Layouts
import ".."
import "../lib/production.js" as Production

ColumnLayout {
    id: pl
    objectName: "planSection"
    property var app
    property var night
    readonly property var plan: Production.planOf(night)
    readonly property var pg: plan ? Production.progress(night, plan) : null
    readonly property var next: plan ? Production.nextMilestone(night) : null
    Layout.fillWidth: true; spacing: 4
    Sec { label: Fq.t("Plan"); action: pl.plan ? Fq.t("open plan →") : Fq.t("make a plan →"); onAct: pl.app.openProduction(pl.night) }
    FText {
        Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: Fq.fsSmall
        color: pl.next && pl.next.due < pl.app.nowTick ? Fq.red : Fq.sub
        text: !pl.plan ? Fq.t("Pick a format and the plan builds itself: a timeline counted back from the date, team, venue checks, run of show, risks.")
            : Fq.t(Production.FORMATS[pl.plan.format].label) + " · " + (pl.pg ? Fq.t("%1 of %2 done", [pl.pg.done, pl.pg.total]) : "")
              + (pl.next ? " · " + Fq.t("next: %1, %2", [pl.next.task, Fq.fmtDate(new Date(pl.next.due), "ddd d MMM")]) : "")
    }
}
