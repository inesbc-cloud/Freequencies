// Freequencies header: dish mark, wordmark, the app's tabs and tools; and, under it, a second row
// with the current tab's sub-sections (Events: Calendar · Production · Reports; Community:
// Network · Resources). Pages anchor to the header's bottom, so the row pushes them down.
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: hdr
    default property alias tools: toolRow.data     // tabs and buttons on the right
    property int overdue: 0          // overdue tasks across all events (#16)
    property var subTabs: []         // [{ k, l }] — the second row; empty = none
    property string subCur: ""
    signal subPicked(string k)
    signal overdueClicked()
    implicitHeight: 62 + (subTabs.length ? 34 : 0)
    color: Fq.ground
    clip: true
    SkinDeco { anchors.fill: parent }
    RowLayout {
        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; height: 62
        anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 12
        Image { source: "dish.png"; Layout.preferredWidth: 40; Layout.preferredHeight: 40; fillMode: Image.PreserveAspectFit; smooth: false }
        DText { text: Fq.t("FREEQUENCIES"); color: Fq.lime; size: 40 }
        Item { Layout.fillWidth: true }
        Rectangle {    // overdue tasks across all events (#16): opens Home, where they're listed
            visible: hdr.overdue > 0; implicitHeight: 24; implicitWidth: odT.implicitWidth + 18; radius: 12
            color: odMA.containsMouse ? Qt.rgba(Fq.warn.r, Fq.warn.g, Fq.warn.b, 0.18) : "transparent"; border.width: 1; border.color: Fq.warn
            FText { id: odT; anchors.centerIn: parent; text: Fq.t(hdr.overdue === 1 ? "%1 overdue task" : "%1 overdue tasks", [hdr.overdue]); color: Fq.warn; font.pixelSize: 12 }
            MouseArea { id: odMA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: hdr.overdueClicked() }
        }
        RowLayout { id: toolRow; spacing: 4 }
    }
    // second row: the sub-sections of the current tab
    Rectangle {
        visible: hdr.subTabs.length > 0
        anchors.left: parent.left; anchors.right: parent.right; y: 62; height: 34
        color: Fq.mantle
        Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: Fq.line }
        Row {
            anchors.left: parent.left; anchors.leftMargin: 10; anchors.bottom: parent.bottom
            Repeater {
                model: hdr.subTabs
                delegate: NavTab { required property var modelData; objectName: "sub_" + modelData.k; small: true
                    text: modelData.l; active: hdr.subCur === modelData.k; onClicked: hdr.subPicked(modelData.k) }
            }
        }
    }
    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Fq.line }
}
