// "Remove this?" before anything is deleted (ADR 0019). ask(title, text, action) opens it; action()
// runs on yes.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import ".."

Win {
    id: cp
    property string text: ""
    property string yes: ""
    property var action: null
    title: "remove.exe"
    width: 400
    function ask(head, body, fn, yesText) { title = head || "remove.exe"; text = body || ""; action = fn; yes = yesText || Fq.t("Remove"); open() }
    FText { Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: 13; textFormat: Text.PlainText; text: cp.text }
    RowLayout { Layout.fillWidth: true; Layout.topMargin: 8; spacing: 8
        Item { Layout.fillWidth: true }
        FqButton { text: Fq.t("Cancel"); onClicked: cp.close() }
        FqButton { objectName: "confirmYes"; text: cp.yes; primary: true; onClicked: { var f = cp.action; cp.close(); if (f) f() } } }
}
