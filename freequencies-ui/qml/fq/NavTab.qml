// A tab in the header: small mono caps, the current one bright with a lime underline. Quieter than
// a button, so the one real action (+ Event) stands out. `small` for the second row (sub-sections).
import QtQuick

Item {
    id: nt
    property string text: ""
    property bool active: false
    property bool small: false
    signal clicked()
    implicitWidth: lbl.implicitWidth + (small ? 20 : 26); implicitHeight: small ? 32 : 40
    MText {
        id: lbl; anchors.centerIn: parent
        text: nt.text; caps: true; font.pixelSize: nt.small ? 11 : 12
        color: nt.active ? Fq.text : (ma.containsMouse ? Fq.text : Fq.faint)
    }
    Rectangle { anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter; width: lbl.implicitWidth; height: 2
        color: Fq.lime; visible: nt.active }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: nt.clicked() }
}
