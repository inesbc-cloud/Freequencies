// People: who's in the collective, the invites out, and a new invite (ADR 0016). Freequencies is
// invite-only: organisers make a one-time code per person; members see who's in.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import ".."
import "../.."
import "../lib/invites.js" as Invites

Win {
    id: pp
    objectName: "peoplePopup"
    property var app
    title: "people.exe"
    width: Math.min(600, (parent ? parent.width : 600) - 40)

    // the new-invite form
    property bool composing: false
    property string role: "member"
    property int days: Invites.DEFAULT_DAYS
    property var picked: ({})            // calId -> true
    property string made: ""             // the message with the code, once made
    property alias forText: forName.text
    readonly property var invitable: app ? Invites.invitable(app.collectiveCals, app.addrFor) : []
    function startInvite() {
        var p = {}; invitable.forEach(function (c) { p[c.id] = true }); picked = p
        role = "member"; days = Invites.DEFAULT_DAYS; made = ""; forName.text = ""; composing = true
    }
    function toggleCal(id) {
        if (app.homeCal && id === app.homeCal.id) return       // the home calendar is always in
        var p = {}; for (var k in picked) p[k] = picked[k]; p[id] = !p[id]; picked = p
    }
    function create() {
        var cals = invitable.filter(function (c) { return !!picked[c.id] }).map(function (c) { return c.id })
        app.createCollectiveInvite({ forName: forName.text, role: role, days: days, cals: cals }, function (code, msg) { pp.made = msg })
    }
    function statusText(x) {
        var d = x.d
        if (x.status === "joined") return Fq.t("joined as %1", [x.joined.name || app.shortAuthor(x.joined.addr)])
        if (x.status === "used") return Fq.t("used")
        if (x.status === "expired") return Fq.t("expired · withdrawing")
        if (x.status === "unknown") return Fq.t("not in your calendars")
        return Fq.t("waiting · expires %1", [Fq.fmtDate(new Date(d.exp), "ddd d MMM")])
    }
    onOpened: { composing = false; made = "" }

    Flickable {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, (pp.parent ? pp.parent.height : 800) - 160)
        contentWidth: width; contentHeight: body.implicitHeight; clip: true
        ScrollBar.vertical: ScrollBar {}
        ColumnLayout {
            id: body
            width: parent.width; spacing: 8

            FText { Layout.fillWidth: true; wrapMode: Text.WordWrap; color: Fq.sub; font.pixelSize: 13; textFormat: Text.PlainText
                text: pp.app && pp.app.canInvite
                    ? Fq.t("%1 is invite-only. Each invite works once, for one person, and runs out.", [pp.app.collectiveName || Fq.t("Your collective")])
                    : Fq.t("%1 is invite-only. Ask an organiser to invite someone.", [pp.app ? (pp.app.collectiveName || Fq.t("Your collective")) : ""]) }

            // Open calendars let anyone holding an old link add nights.
            Repeater {
                model: pp.app ? pp.app.openCollectiveCals : []
                delegate: RowLayout { required property var modelData; Layout.fillWidth: true; spacing: 8
                    FText { Layout.fillWidth: true; wrapMode: Text.WordWrap; color: Fq.warn; font.pixelSize: 12; textFormat: Text.PlainText
                        text: Fq.t("“%1” is Open: anyone with an old link to it can add nights.", [modelData.name || ""]) }
                    FqButton { text: Fq.t("Members only"); onClicked: pp.app.closeCalendar(modelData) } }
            }

            // ── new invite ──
            FqButton { visible: !!pp.app && pp.app.canInvite && !pp.composing; text: Fq.t("+ Invite someone"); primary: true; onClicked: pp.startInvite() }
            ColumnLayout {
                visible: pp.composing && pp.made === ""
                Layout.fillWidth: true; spacing: 6
                FText { text: Fq.t("Who is it for?"); color: Fq.faint; font.pixelSize: 12 }
                Field { id: forName; Layout.fillWidth: true; placeholderText: Fq.t("Their name, so you know which invite is whose") }
                FText { text: Fq.t("As"); color: Fq.faint; font.pixelSize: 12 }
                Repeater {
                    model: Invites.ROLES
                    delegate: Rectangle { required property var modelData
                        Layout.fillWidth: true; implicitHeight: rc.implicitHeight + 12; color: pp.role === modelData.k ? Fq.surface : "transparent"
                        border.width: 1; border.color: pp.role === modelData.k ? Fq.lime : Fq.line
                        ColumnLayout { id: rc; anchors.left: parent.left; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; anchors.margins: 8; spacing: 0
                            FText { text: Fq.t(modelData.title); font.pixelSize: 13; font.bold: true }
                            FText { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: Fq.t(modelData.desc); color: Fq.sub; font.pixelSize: 12 } }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: pp.role = modelData.k } }
                }
                FText { text: Fq.t("Runs out after"); color: Fq.faint; font.pixelSize: 12 }
                Flow { Layout.fillWidth: true; spacing: 6
                    Repeater { model: Invites.EXPIRY
                        delegate: Chip { required property var modelData; text: Fq.t(modelData.title); on: pp.days === modelData.days; onClicked: pp.days = modelData.days } } }
                FText { visible: pp.invitable.length > 1; text: Fq.t("Calendars they join"); color: Fq.faint; font.pixelSize: 12 }
                Flow { visible: pp.invitable.length > 1; Layout.fillWidth: true; spacing: 6
                    Repeater { model: pp.invitable
                        delegate: Chip { required property var modelData; text: modelData.name || "?"; on: !!pp.picked[modelData.id]
                            enabled_: !(pp.app.homeCal && modelData.id === pp.app.homeCal.id); onClicked: pp.toggleCal(modelData.id) } } }
                RowLayout { Layout.fillWidth: true; Layout.topMargin: 4; spacing: 8
                    Item { Layout.fillWidth: true }
                    FqButton { text: Fq.t("Cancel"); onClicked: pp.composing = false }
                    FqButton { text: Fq.t("Make invite"); primary: true; enabled: forName.text.trim() !== "" && !pp.app.collInviteBusy; onClicked: pp.create() } }
            }
            ColumnLayout {
                visible: pp.made !== ""
                Layout.fillWidth: true; spacing: 6
                FText { text: Fq.t("Send this privately. Whoever uses it first gets in."); color: Fq.lime; font.pixelSize: 13 }
                TextArea { Layout.fillWidth: true; readOnly: true; selectByMouse: true; wrapMode: TextEdit.WrapAnywhere; text: pp.made
                    color: Fq.text; font.pixelSize: 12; font.family: Fq.body
                    background: Rectangle { color: Fq.mantle; border.width: 1; border.color: Fq.line } }
                RowLayout { Layout.fillWidth: true; spacing: 8
                    Item { Layout.fillWidth: true }
                    FqButton { text: Fq.t("Done"); onClicked: { pp.composing = false; pp.made = "" } }
                    FqButton { text: Fq.t("Copy invite"); primary: true; onClicked: pp.app.copyText(pp.made) } }
            }

            // ── invites out (organisers) ──
            FText { visible: !!pp.app && pp.app.canInvite && pp.app.inviteList.length > 0; text: Fq.t("Invites"); color: Fq.faint; font.pixelSize: 12; Layout.topMargin: 6 }
            Repeater {
                model: pp.app && pp.app.canInvite ? pp.app.inviteList : []
                delegate: RowLayout { required property var modelData; Layout.fillWidth: true; spacing: 8
                    ColumnLayout { Layout.fillWidth: true; spacing: 0
                        FText { textFormat: Text.PlainText; text: (modelData.d.for || "?") + " · " + Fq.t(Invites.roleOf(modelData.d.role).title); font.pixelSize: 13; elide: Text.ElideRight; Layout.fillWidth: true }
                        FText { textFormat: Text.PlainText; text: pp.statusText(modelData) + (modelData.d.by ? " · " + Fq.t("from %1", [modelData.d.by]) : ""); color: modelData.status === "expired" ? Fq.warn : Fq.sub; font.pixelSize: 11; elide: Text.ElideRight; Layout.fillWidth: true } }
                    Link { visible: modelData.status === "waiting" && pp.app.inviteCodeAgain(modelData) !== ""; text: Fq.t("Copy"); onClicked: pp.app.copyText(pp.app.inviteCodeAgain(modelData)) }
                    Link { visible: modelData.status === "waiting" || modelData.status === "expired"; text: Fq.t("Withdraw"); onClicked: pp.app.withdrawInvite(modelData) } }
            }

            // ── people ──
            FText { text: Fq.t("In the collective"); color: Fq.faint; font.pixelSize: 12; Layout.topMargin: 6 }
            Repeater {
                model: pp.app ? pp.app.people : []
                delegate: RowLayout { required property var modelData; Layout.fillWidth: true; spacing: 8
                    readonly property bool me: modelData.addr === pp.app.addrFor(pp.app.homeCal)
                    FText { textFormat: Text.PlainText; Layout.fillWidth: true; elide: Text.ElideRight; font.pixelSize: 13
                        text: (modelData.name || pp.app.shortAuthor(modelData.addr)) + (parent.me ? Fq.t("  (you)") : "") }
                    FText { text: Fq.t(modelData.title); color: Fq.sub; font.pixelSize: 12 }
                    Link { visible: pp.app.canInvite && !modelData.owner && !parent.me
                        text: modelData.role === "viewer" ? Fq.t("Make organiser") : Fq.t("Make member")
                        onClicked: pp.app.setPersonRole(modelData.addr, modelData.role === "viewer" ? "organiser" : "member") }
                    Link { visible: pp.app.canInvite && !modelData.owner && !parent.me; text: Fq.t("Remove"); onClicked: pp.app.removePerson(modelData.addr) } }
            }
            FText { visible: !!pp.app && pp.app.canInvite; Layout.fillWidth: true; wrapMode: Text.WordWrap; color: Fq.faint; font.pixelSize: 11
                text: Fq.t("Removing someone stops their changes counting from now on. They keep what they already saw on their device.") }

            // ── here without an invite (organisers) ──
            FText { visible: !!pp.app && pp.app.strangers.length > 0; text: Fq.t("Here without an invite"); color: Fq.faint; font.pixelSize: 12; Layout.topMargin: 6 }
            FText { visible: !!pp.app && pp.app.strangers.length > 0; Layout.fillWidth: true; wrapMode: Text.WordWrap; color: Fq.sub; font.pixelSize: 12
                text: Fq.t("They joined with an old calendar link, before invites. Let them in, or leave them out: on a members-only calendar they can't add nights.") }
            Repeater {
                model: pp.app ? pp.app.strangers : []
                delegate: RowLayout { required property var modelData; Layout.fillWidth: true; spacing: 8
                    FText { textFormat: Text.PlainText; Layout.fillWidth: true; elide: Text.ElideRight; font.pixelSize: 13; text: modelData.name || pp.app.shortAuthor(modelData.addr) }
                    Link { text: Fq.t("Let in as member"); onClicked: pp.app.letIn(modelData.addr, "member") } }
            }
        }
    }
    RowLayout { Layout.fillWidth: true; Layout.topMargin: 8
        Item { Layout.fillWidth: true }
        FqButton { text: Fq.t("Close"); onClicked: pp.close() } }
}
