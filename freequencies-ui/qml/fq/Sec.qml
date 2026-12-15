// Section head in the night panel: ">_ LABEL ─────────── action"
import QtQuick
import QtQuick.Layouts

RowLayout {
    id: sec
    property string label: ""
    property string action: ""             // e.g. Fq.t("+ artist"); empty = none
    signal act()
    Layout.fillWidth: true; Layout.topMargin: Fq.s5; Layout.bottomMargin: Fq.s1; spacing: Fq.s2
    MText { text: ">_"; color: Fq.lime; opacity: 0.8 }
    MText { text: sec.label; caps: true; color: Fq.sub }
    Rectangle { Layout.fillWidth: true; height: 1; color: Fq.line }
    MText {
        visible: sec.action !== ""; text: sec.action; caps: true; color: am.containsMouse ? Fq.text : Fq.acid
        MouseArea { id: am; anchors.fill: parent; anchors.margins: -5; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sec.act() }
    }
}
