// A Freequencies dialog: dark frame, a lime rule on top and a mono title bar ("name.exe"), modal, centred.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Popup {
    id: win
    property string title: ""
    default property alias body: content.data
    anchors.centerIn: Overlay.overlay
    width: 460; modal: true; padding: 0
    Overlay.modal: Rectangle { color: Qt.rgba(0, 0, 0, 0.6) }
    background: Rectangle { color: Fq.ground; border.width: Fq.bw; border.color: Fq.rule
        Rectangle { width: parent.width; height: 2; color: Fq.lime } }
    contentItem: ColumnLayout {
        spacing: 0
        Rectangle {
            Layout.fillWidth: true; Layout.preferredHeight: 34; color: Fq.mantle
            MText { x: Fq.s4; anchors.verticalCenter: parent.verticalCenter; text: win.title; caps: true; color: Fq.lime }
            MText { anchors.right: parent.right; anchors.rightMargin: Fq.s4; anchors.verticalCenter: parent.verticalCenter; text: "✕"; color: xm.containsMouse ? Fq.text : Fq.faint; font.pixelSize: 13
                MouseArea { id: xm; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.close() } }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Fq.line }
        }
        ColumnLayout { id: content; Layout.fillWidth: true; Layout.margins: 20; spacing: Fq.s2 }
    }
}
