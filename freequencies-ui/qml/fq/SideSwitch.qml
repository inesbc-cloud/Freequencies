// Promo's two sides (ADR 0023): PROMOTER (a night's campaign) | ARTIST (your own tour dates, shows
// and releases). One switch, shared by the Asset creator and the Campaign planner; the choice is
// kept on this computer.
import QtQuick
import QtQuick.Layouts

RowLayout {
    id: sw
    property var app
    spacing: 0
    Repeater {
        model: [{ k: "promoter", l: "Promoter" }, { k: "artist", l: "Artist" }]
        delegate: Rectangle {
            required property var modelData
            readonly property bool on: sw.app.promoSide === modelData.k
            objectName: "promoSide_" + modelData.k
            Layout.fillWidth: true; implicitHeight: 34; implicitWidth: st.implicitWidth + 28
            color: on ? Fq.lime : (sm.containsMouse ? Fq.surface2 : Fq.surface)
            border.width: Fq.skin === "pixel" ? Fq.bw : 1; border.color: on ? Fq.lime : Fq.line
            FText { id: st; anchors.centerIn: parent; text: Fq.t(modelData.l).toUpperCase(); color: parent.on ? Fq.ink : Fq.sub; font.pixelSize: 12; font.letterSpacing: 1.2; font.weight: Font.Medium }
            MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sw.app.setPromoSide(modelData.k) }
        }
    }
}
