// An outlined label: status, type, calendar.
import QtQuick

Rectangle {
    id: bd
    property string text: ""
    property color tone: Fq.lime
    height: 18; width: t.implicitWidth + 12; color: "transparent"; border.width: 1; border.color: Qt.rgba(tone.r, tone.g, tone.b, 0.55)
    MText { id: t; anchors.centerIn: parent; text: bd.text; caps: true; color: bd.tone; font.pixelSize: 10 }
}
