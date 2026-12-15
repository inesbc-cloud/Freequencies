// "edit" and "remove" on an entry (ADR 0019): the person who added it can change or remove it;
// organisers (editors of the calendar) can remove it too, for duplicates and spam.
import QtQuick

Row {
    id: ol
    property bool mine: false
    property bool mod: false
    property bool canEdit: true
    signal edit()
    signal remove()
    spacing: 12
    Link { visible: ol.mine && ol.canEdit; text: Fq.t("edit"); tone: Fq.faint; onClicked: ol.edit() }
    Link { visible: ol.mine || ol.mod; text: ol.mine ? Fq.t("remove") : Fq.t("remove (organiser)"); tone: ol.mine ? Fq.red : Fq.faint; onClicked: ol.remove() }
}
