// A step that folds: "01  WORDS ─── summary  ▾". Open shows its content; closed shows only the
// summary line, so a long form reads as a few short steps.
import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: fold
    property string step: ""              // "01"
    property string label: ""
    property string summary: ""           // shown when closed
    property bool open: true
    default property alias body: inner.data
    Layout.fillWidth: true; spacing: Fq.s2
    Item {
        Layout.fillWidth: true; implicitHeight: 30
        RowLayout {
            anchors.fill: parent; spacing: Fq.s2
            MText { text: fold.step; color: Fq.lime; visible: fold.step !== "" }
            MText { text: fold.label; caps: true; color: fold.open ? Fq.text : Fq.sub }
            Rectangle { Layout.fillWidth: true; height: 1; color: Fq.line; Layout.alignment: Qt.AlignVCenter }
            FText { visible: !fold.open && fold.summary !== ""; text: fold.summary; color: Fq.faint; font.pixelSize: Fq.fsSmall
                    elide: Text.ElideRight; Layout.maximumWidth: fold.width * 0.55 }
            MText { text: fold.open ? "−" : "+"; color: hm.containsMouse ? Fq.text : Fq.faint; font.pixelSize: 13 }
        }
        MouseArea { id: hm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: fold.open = !fold.open }
    }
    ColumnLayout { id: inner; visible: fold.open; Layout.fillWidth: true; Layout.bottomMargin: Fq.s3; spacing: Fq.s2 }
}
