// A toggle chip: soft fill when off, filled with its accent when on.
import QtQuick

Rectangle {
    id: chip
    property string text: ""
    property bool on: false
    property color accent: Fq.lime
    property bool enabled_: true
    signal clicked()
    implicitHeight: 28; implicitWidth: t.implicitWidth + 22
    height: implicitHeight; width: implicitWidth
    opacity: enabled_ ? 1 : 0.5
    color: on ? accent : (m.containsMouse ? Fq.surface2 : Fq.surface)
    border.width: Fq.skin === "pixel" ? Fq.bw : 1; border.color: on ? accent : (m.containsMouse ? Fq.rule : Fq.line)
    FText { id: t; anchors.centerIn: parent; text: chip.text; color: chip.on ? Fq.ink : (m.containsMouse ? Fq.text : Fq.sub); font.pixelSize: Fq.fsSmall; font.weight: chip.on ? Font.Medium : Font.Normal }
    MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (chip.enabled_) chip.clicked() }
}
