// The EPK one-sheet (ADR 0024) at its real size (1240 × 1754, A4 at 150 dpi): photo, name, bio,
// and the facts a promoter needs. ArtistKitView shows it scaled and saves it with grabToImage.
import QtQuick
import QtQuick.Layouts
import ".."
import "../lib/artist.js" as Artist

Rectangle {
    id: sh
    property var e: ({})
    property string photo: ""
    property string lang: "en"
    readonly property var w: Artist.EPK_WORDS[lang] || Artist.EPK_WORDS.en
    function s(k) { return String((e && e[k]) || "").trim() }
    width: 1240; height: 1754; color: "#f1efe9"; clip: true
    Rectangle { id: ph; width: parent.width; height: 760; color: "#2b2b2b"
        Image { anchors.fill: parent; visible: sh.photo !== ""; source: sh.photo; fillMode: Image.PreserveAspectCrop; sourceSize.width: 2400; cache: false; smooth: true }
        Text { anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: 80; width: parent.width - 160
               text: (sh.s("name") || "ARTIST NAME").toUpperCase(); color: "#ffffff"; font.family: Fq.bebas; font.pixelSize: 190; lineHeight: 0.85
               wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; textFormat: Text.PlainText; style: Text.Raised; styleColor: "#33000000" } }
    ColumnLayout {
        x: 80; y: ph.height + 60; width: sh.width - 160; spacing: 22
        Text { visible: text !== ""; Layout.fillWidth: true; text: [sh.s("pronouns"), sh.s("based"), sh.s("genres")].filter(function (x) { return !!x }).join("  ·  ").toUpperCase()
               color: "#111111"; font.family: "Helvetica Neue"; font.pixelSize: 32; font.weight: Font.DemiBold; font.letterSpacing: 2; wrapMode: Text.Wrap; textFormat: Text.PlainText }
        Text { Layout.fillWidth: true; text: sh.lang === "pt" ? (sh.s("bioPt") || sh.s("bio")) : (sh.s("bio") || sh.s("bioPt")); color: "#111111"; font.family: "Helvetica Neue"; font.pixelSize: 34
               lineHeight: 1.25; wrapMode: Text.Wrap; maximumLineCount: 9; elide: Text.ElideRight; textFormat: Text.PlainText }
        Rectangle { Layout.fillWidth: true; height: 3; color: "#111111" }
        GridLayout {
            Layout.fillWidth: true; columns: 2; columnSpacing: 40; rowSpacing: 14
            Repeater {
                model: [["listen", sh.w.listen], ["links", sh.w.links], ["press", sh.w.press], ["rider", sh.w.rider], ["fee", sh.w.fee], ["contact", sh.w.contact]].filter(function (p) { return !!sh.s(p[0]) })
                delegate: ColumnLayout { required property var modelData; Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.columnSpan: modelData[0] === "press" || modelData[0] === "rider" ? 2 : 1; spacing: 2
                    Text { text: modelData[1].toUpperCase(); color: "#555555"; font.family: "Helvetica Neue"; font.pixelSize: 24; font.weight: Font.DemiBold; font.letterSpacing: 2 }
                    Text { Layout.fillWidth: true; text: sh.s(modelData[0]); color: "#111111"; font.family: "Helvetica Neue"; font.pixelSize: 30; wrapMode: Text.Wrap; maximumLineCount: 4; elide: Text.ElideRight; textFormat: Text.PlainText } }
            }
        }
    }
}
