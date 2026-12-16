// PRIVACY (ADR 0021): the switches for what this computer asks other websites for, and a plain
// summary of who can see what. The switches are kept on this computer only.
import QtQuick
import QtQuick.Layouts
import ".."
import "../lib/privacy.js" as Privacy

Win {
    id: pp
    objectName: "privacyPopup"
    property var app
    title: "privacy.exe"
    width: Math.min(560, (parent ? parent.width : 560) - 40)

    DText { Layout.fillWidth: true; text: Fq.t("PRIVACY"); size: 30 }
    FText { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.sub; font.pixelSize: 13
        text: Fq.t("There's no Freequencies server. What you add is kept on your computer and travels person to person, locked with each calendar's key. It isn't a blockchain: nothing is public unless you make a public copy.") }

    Label_ { Layout.topMargin: 8; text: Fq.t("What this computer asks other websites for").toUpperCase() }
    Repeater { model: Privacy.SWITCHES
        delegate: ColumnLayout { required property var modelData; Layout.fillWidth: true; spacing: 2
            Chip { text: (pp.app.privacy[modelData.k] ? "●  " : "○  ") + Fq.t(modelData.l); on: !!pp.app.privacy[modelData.k]
                   onClicked: pp.app.setPrivacy(modelData.k, !pp.app.privacy[modelData.k]) }
            FText { Layout.fillWidth: true; Layout.bottomMargin: 4; wrapMode: Text.Wrap; color: Fq.faint; font.pixelSize: 12; text: Fq.t(modelData.d) } } }
    FText { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Fq.faint; font.pixelSize: 12
        text: Fq.t("Links you click open in your browser, and that website sees your visit. Maps are drawn on this computer: nothing is fetched for them.") }

    Label_ { Layout.topMargin: 8; text: Fq.t("Who sees what").toUpperCase() }
    Repeater { model: [
            "Your collective's calendars, events, tasks, budget and files: the people you invited, plus anyone who still has an old share link (close those in People → Members only).",
            "Network, Artist pool and Press: everyone in Lisboa, the calendar shared between collectives, and anyone who joins it later.",
            "Someone you remove can't change anything any more, but keeps what had already reached them, and could still read what syncs next. Taking a key back needs a change in Scala.",
            "Deleting something removes it for everyone, but can't wipe copies people already had.",
            "Your shortlist, alerts, these switches and the weather are kept only on this computer."]
        delegate: FText { required property var modelData; Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: 12; text: "·  " + Fq.t(modelData) } }
}
