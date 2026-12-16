// A post in the campaign planner (CampaignView.qml): tick · when (T-n) · channel · what · make the image.
import QtQuick
import QtQuick.Layouts
import ".."
import "../lib/promo.js" as Promo
import "../lib/ext.js" as Ext

Rectangle {
    id: pr
    property var view
    property var n
    property var p
    property bool showEvent: false
    readonly property string state_: Promo.stateOf(p, pr.view.now)
    readonly property string tpl: Promo.tplOf(p.d)
    readonly property bool editable: !!n && pr.view.app.canEditNight(n)
    implicitHeight: prc.implicitHeight + 22
    color: prm.containsMouse ? Fq.surface : "transparent"
    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Fq.line }
    MouseArea { id: prm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        onClicked: { if (pr.showEvent) pr.view.pickedId = pr.n.id; else if (pr.editable) pr.view.editPost(pr.n, pr.p) } }
    RowLayout {
        id: prc
        x: Fq.s1; width: parent.width - Fq.s2; anchors.verticalCenter: parent.verticalCenter; spacing: Fq.s3
        Rectangle {   // posted?
            implicitWidth: 16; implicitHeight: 16
            color: pr.state_ === "done" ? Fq.lime : "transparent"; border.width: 1; border.color: pr.state_ === "done" ? Fq.lime : Fq.rule
            MText { anchors.centerIn: parent; visible: pr.state_ === "done"; text: "✓"; color: Fq.ink; font.bold: true }
            MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; enabled: pr.editable; onClicked: pr.view.toggle(pr.n, pr.p) }
        }
        ColumnLayout { Layout.preferredWidth: 128; spacing: 1
            MText { text: Ext.num(pr.p.d.when) !== null ? Fq.fmtDateTime(new Date(pr.p.d.when), "ddd d MMM hh:mm") : Fq.t("no date"); color: pr.view.stateColor(pr.state_) }
            MText { text: pr.state_ === "late" ? Fq.t("late") : Fq.t(Promo.tLabel(Ext.num(pr.p.d.when), pr.n ? pr.view.showOf(pr.n) : undefined)); color: pr.state_ === "late" ? Fq.red : Fq.faint; font.pixelSize: 10 } }
        Badge { text: Fq.t(pr.p.d.channel || "Other"); tone: pr.state_ === "done" ? Fq.faint : Fq.sub }
        ColumnLayout { Layout.fillWidth: true; spacing: 1
            FText { Layout.fillWidth: true; elide: Text.ElideRight; text: pr.p.d.text || ""; color: pr.state_ === "done" ? Fq.faint : Fq.text; font.strikeout: pr.state_ === "done" }
            MText { visible: pr.showEvent; Layout.fillWidth: true; elide: Text.ElideRight; color: Fq.faint
                text: pr.n ? Fq.fmtDate(new Date(pr.view.showOf(pr.n)), "dd.MM") + "  " + (pr.n.title || "") : "" } }
        Link { visible: pr.tpl !== "" && pr.state_ !== "done"; text: Fq.t("make it →"); onClicked: pr.view.asset(pr.n, pr.p) }
    }
}
