// Body text in Space Grotesk (Fq.body). Use instead of LogosText for everything but display type
// (DText) and small mono labels (MText). Default size Fq.fsBody.
// A separate file, not an inline component: Scala's rule for every Qt runtime Basecamp bundles.
import QtQuick
import Logos.Controls

LogosText {
    textFormat: Text.PlainText
    font.family: Fq.body
    font.pixelSize: Fq.fsBody
    color: Fq.text
}
