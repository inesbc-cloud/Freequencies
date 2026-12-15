// Alerts (ADR 0015): what changed for me in the shared calendars and the Network since I last
// looked, newest first; which kinds to follow; desktop notifications on or off. Opening it marks
// everything as read (what was new stays highlighted until it closes).
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import ".."
import "../.."
import "../lib/alerts.js" as Alerts

Win {
    id: ap
    objectName: "alertsPopup"
    property var app
    property var snap: []
    property bool showSettings: false
    title: "alerts.exe"
    width: Math.min(560, (parent ? parent.width : 560) - 40)
    function show() { snap = app.alertList; showSettings = false; open(); app.readAlerts() }

    RowLayout { Layout.fillWidth: true
        DText { Layout.fillWidth: true; text: Fq.t("ALERTS"); size: 30 }
        Link { text: ap.showSettings ? Fq.t("back to alerts") : Fq.t("settings"); onClicked: ap.showSettings = !ap.showSettings } }

    ScrollView {
        visible: !ap.showSettings
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(Math.max(list.implicitHeight, 60), (ap.parent ? ap.parent.height : 800) - 200)
        contentWidth: availableWidth; clip: true
        ColumnLayout { id: list; width: parent.width; spacing: 0
            FText { visible: ap.snap.length === 0; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub; font.pixelSize: 13
                text: Fq.t("Nothing new. Comments, replies, borrow requests, poll answers, new events in shared calendars and tasks due soon show up here.") }
            Repeater { model: ap.snap
                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true; Layout.preferredHeight: ac.implicitHeight + 16; color: aMA.containsMouse ? Fq.surface : "transparent"
                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Fq.line }
                    Rectangle { visible: modelData.unread; width: 3; height: parent.height; color: Fq.lime }
                    ColumnLayout { id: ac; x: 12; y: 8; width: parent.width - 24; spacing: 2
                        RowLayout { Layout.fillWidth: true; spacing: 8
                            FText { Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: 13; font.bold: modelData.unread; textFormat: Text.PlainText; text: ap.app.alertTitle(modelData) }
                            FText { color: Fq.faint; font.pixelSize: 11
                                text: modelData.kind === "task" ? Fq.fmtDateTime(new Date(modelData.due), "ddd hh:mm") : modelData.kind === "night" ? Fq.fmtDate(new Date(modelData.start), "ddd d MMM") : Fq.fmtDateTime(new Date(modelData.when), "d MMM hh:mm") } }
                        FText { visible: !!modelData.body; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub; font.pixelSize: 12; textFormat: Text.PlainText; maximumLineCount: 2; elide: Text.ElideRight; text: modelData.body || "" } }
                    MouseArea { id: aMA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { ap.close(); ap.app.openAlert(modelData) } }
                } }
        }
    }

    ColumnLayout { visible: ap.showSettings; Layout.fillWidth: true; spacing: 6
        Label_ { text: Fq.t("Tell me about").toUpperCase() }
        Repeater { model: Alerts.KINDS
            delegate: Chip { required property var modelData; text: (ap.app.alertsOff[modelData.k] === false ? "○  " : "●  ") + Fq.t(modelData.l)
                on: ap.app.alertsOff[modelData.k] !== false; onClicked: ap.app.setAlertKind(modelData.k, ap.app.alertsOff[modelData.k] === false) } }
        Label_ { Layout.topMargin: 10; text: Fq.t("On the desktop").toUpperCase() }
        Chip { text: Fq.t("Also show them as desktop notifications"); on: ap.app.alertsDesktop; enabled_: ap.app.canDesktopNotify; onClicked: ap.app.alertsDesktop = !ap.app.alertsDesktop }
        FText { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.faint; font.pixelSize: 12
            text: ap.app.canDesktopNotify ? Fq.t("Event reminders go to the desktop too. Alerts only arrive while Basecamp is open: there's no server to push them.")
                                          : Fq.t("Desktop notifications need the freequencies_core package 0.4.0 or newer. Until then, alerts show here and reminders as the banner at the top.") }
    }
}
