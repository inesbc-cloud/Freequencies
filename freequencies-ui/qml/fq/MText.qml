// Small mono type (Fq.mono, Space Mono): labels, times, counts, section heads. Pairs with FText
// (Space Grotesk, its sibling) and DText (Bebas). Uppercase labels get Fq.track spacing.
import QtQuick
import Logos.Controls

LogosText {
    property bool caps: false
    textFormat: Text.PlainText
    font.family: Fq.mono
    font.pixelSize: Fq.fsMeta
    font.letterSpacing: caps ? Fq.track : 0.2
    font.capitalization: caps ? Font.AllUppercase : Font.MixedCase
    color: Fq.sub
}
