// One availability poll ("when can you?"): each date or slot with who's free. Tap your box to cycle
// free → maybe → not free. Each person's newest answer counts; the best options are bold.
import QtQuick
import QtQuick.Layouts
import ".."
import "../.."
import "../lib/network.js" as Network

Rectangle {
    id: ac
    property var app
    property var host                          // the event (or network anchor) the poll lives on
    property var avail                         // { id, author, d: { q, options, closes } }
    signal edit()
    readonly property string me: app.meOn(host)
    readonly property var t: Network.availTally(host, avail, me, app.nowTick)
    Layout.fillWidth: true; implicitHeight: acc.implicitHeight + 20
    color: Fq.mantle; border.width: Fq.bw; border.color: Fq.line
    function cycle(i) {
        if (!ac.app.availName) { ac.app.notify(Fq.t("Add your name first, so people know who's free."), true); return }
        ac.app.answerAvail(ac.host, ac.avail.id, Network.availCycle(ac.t.mine, i))
    }
    ColumnLayout {
        id: acc
        x: 12; y: 10; width: parent.width - 24; spacing: 5
        RowLayout { Layout.fillWidth: true
            FText { Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: 14; font.bold: true; textFormat: Text.PlainText; text: "📅 " + ac.avail.d.q }
            Badge { visible: ac.t.closed; text: Fq.t("closed"); tone: Fq.faint }
            Link { visible: ac.app.isMineOn(ac.host, ac.avail.author); text: Fq.t("edit"); tone: Fq.faint; onClicked: ac.edit() } }
        RowLayout { visible: !ac.app.availName && !ac.t.closed; Layout.fillWidth: true; spacing: 6
            Field { id: nameField; Layout.fillWidth: true; placeholderText: Fq.t("Your name (shown to others)")
                onAccepted: if (text.trim()) ac.app.availName = text.trim().slice(0, 40) }
            FqButton { text: Fq.t("OK"); onClicked: if (nameField.text.trim()) ac.app.availName = nameField.text.trim().slice(0, 40) } }
        Repeater {
            model: ac.t.rows
            delegate: Item {
                id: row
                required property var modelData
                required property int index
                readonly property string state_: ac.t.mine ? (ac.t.mine.yes.indexOf(index) >= 0 ? "yes" : ac.t.mine.maybe.indexOf(index) >= 0 ? "maybe" : "") : ""
                Layout.fillWidth: true; implicitHeight: Math.max(30, rc.implicitHeight + 8)
                Rectangle { anchors.fill: parent; color: "transparent"; border.width: 1; border.color: ac.t.best.indexOf(row.index) >= 0 ? Fq.lime : Fq.line }
                Rectangle { height: parent.height; width: ac.t.people.length ? parent.width * (row.modelData.yes.length + row.modelData.maybe.length * 0.5) / ac.t.people.length : 0; color: Fq.lime; opacity: 0.16 }
                RowLayout {
                    id: rc
                    x: 6; width: parent.width - 12; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                    Rectangle {   // my box
                        width: 22; height: 22; color: row.state_ === "yes" ? Fq.lime : "transparent"; border.width: 1; border.color: row.state_ ? Fq.lime : Fq.sub
                        FText { anchors.centerIn: parent; font.pixelSize: 13; font.bold: true; color: row.state_ === "yes" ? Fq.ink : Fq.lime; text: row.state_ === "yes" ? "✓" : row.state_ === "maybe" ? "?" : "" }
                        MouseArea { anchors.fill: parent; anchors.margins: -4; enabled: !ac.t.closed; cursorShape: Qt.PointingHandCursor; onClicked: ac.cycle(row.index) }
                    }
                    FText { Layout.preferredWidth: Math.min(220, rc.width * 0.4); elide: Text.ElideRight; font.pixelSize: 13; textFormat: Text.PlainText
                        font.bold: ac.t.best.indexOf(row.index) >= 0; text: row.modelData.label }
                    FText { Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: 12; color: Fq.sub; textFormat: Text.PlainText
                        text: row.modelData.yes.join(", ") + (row.modelData.maybe.length ? (row.modelData.yes.length ? " · " : "") + Fq.t("maybe: %1", [row.modelData.maybe.join(", ")]) : "") }
                    FText { font.pixelSize: 12; color: Fq.sub; text: row.modelData.yes.length + (row.modelData.maybe.length ? "+" + row.modelData.maybe.length : "") }
                }
            }
        }
        FText { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.faint; font.pixelSize: 11
            text: Fq.t("%1 answered", [ac.t.people.length]) + (ac.avail.d.closes ? " · " + Fq.t("closes %1", [ac.avail.d.closes]) : "")
                  + (ac.app.availName ? " · " + Fq.t("you're %1", [ac.app.availName]) : "") + " · " + Fq.t("tap your box: ✓ free, ? maybe, empty = no") }
    }
}
