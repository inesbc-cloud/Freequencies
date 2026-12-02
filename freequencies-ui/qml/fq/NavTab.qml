// A tab in the header: plain text, the current one bright with a lime underline. Quieter than a
// button, so the one real action (+ Event) stands out. `small` for the second row (sub-sections).
import QtQuick

Item {
    id: nt
    property string text: ""
    property bool active: false
    property bool small: false
    signal clicked()
    implicitWidth: lbl.implicitWidth + (small ? 18 : 24); implicitHeight: small ? 30 : 36
    FText {
        id: lbl; anchors.centerIn: parent
        text: nt.text; font.pixelSize: nt.small ? 12 : 13; font.letterSpacing: 1.2; font.capitalization: Font.AllUppercase
        font.bold: nt.active
        color: nt.active ? Fq.text : (ma.containsMouse ? Fq.text : Fq.sub)
    }
    Rectangle { anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter; width: lbl.implicitWidth + 4; height: nt.small ? 2 : 3
        color: Fq.lime; visible: nt.active }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: nt.clicked() }
}
