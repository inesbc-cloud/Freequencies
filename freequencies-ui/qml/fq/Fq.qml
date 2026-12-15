// Freequencies design tokens (the site + posters): one place for colours and fonts,
// shared by the view and every file in fq/. Scala's own colour names in FreequenciesView.qml
// (cBase, cBlue, …) point here, so Scala's code keeps working unchanged.
pragma Singleton
import QtQuick
import QtCore
import "lib/i18n.js" as I18n

QtObject {
    // ── skins: classic (terminal green), pixel (8-bit universe) ──
    // Every colour below comes from the chosen skin; the switcher sits bottom right, remembered.
    readonly property string skin: langStore.skin === "pixel" ? "pixel" : "classic"
    function setSkin(k) { langStore.skin = k === "pixel" ? k : "classic" }
    readonly property var skins: ["classic", "pixel"]
    readonly property var pal: ({
        // near-black with a whisper of green, bone-white type, lime only where it means something
        classic: { ground: "#070807", mantle: "#0b0d0b", surface: "#121512", surface2: "#1a1f1a", line: "#1f251f", rule: "#2c342c", ink: "#070807",
                   text: "#e9ece4", sub: "#a7ada2", faint: "#6b7267", lime: "#6ef600", acid: "#9dff5c", signal: "#4aa8ff", bracket: "#2f6bff",
                   warn: "#ffc531", red: "#ff5a4a", pink: "#ff6ad5", listing: "#ff6ad5",
                   swatch: ["#6ef600", "#4aa8ff", "#ff6ad5", "#ffc531", "#3fe0d0", "#b98cff", "#ff8a3d", "#7bf686"] },
        // 8-bit on paper: an off-white ground, deep-space navy ink, magenta and teal, a limited
        // palette dark enough to read on a light page (it used to be purple-black space)
        pixel:   { ground: "#f3f0e6", mantle: "#ebe7da", surface: "#e2ddcd", surface2: "#d6d0bc", line: "#d3cdd9", rule: "#8b86b3", ink: "#fbf8ef",
                   text: "#1d1b4b", sub: "#46447a", faint: "#7f7da3", lime: "#d4168f", acid: "#007f95", signal: "#0a7fa8", bracket: "#5b3fd1",
                   warn: "#b06f00", red: "#cc2b2b", pink: "#b81f8a", listing: "#d35a00",
                   swatch: ["#d4168f", "#007f95", "#b58500", "#1f9a3c", "#d35a00", "#5b3fd1", "#cc2b2b", "#1d1b4b"] }
    })
    readonly property var p: pal[skin] || pal.classic
    readonly property color ground:   p.ground
    readonly property color mantle:   p.mantle
    readonly property color surface:  p.surface
    readonly property color surface2: p.surface2
    readonly property color line:     p.line      // hairlines between things (rows, panes)
    readonly property color rule:     p.rule      // a stronger line: outlines of fields, buttons, frames
    readonly property color ink:      p.ink       // text on the primary colour
    readonly property color text:     p.text
    readonly property color sub:      p.sub
    readonly property color faint:    p.faint
    readonly property color lime:     p.lime      // primary
    readonly property color acid:     p.acid
    readonly property color signal:   p.signal
    readonly property color bracket:  p.bracket
    readonly property color warn:     p.warn
    readonly property color red:      p.red
    readonly property color pink:     p.pink
    readonly property color listing:  p.listing   // other people's public events (Luma…): never a status colour
    // status colours (Hold / Confirmed / Cancelled), ADR 0001 §4
    readonly property color hold:     signal
    readonly property color confirmed: lime
    readonly property color cancelled: red
    readonly property var swatch: p.swatch
    readonly property int bw: skin === "pixel" ? 2 : 1     // border width: chunky in 8-bit

    // ── type: three faces, each with one job ──
    //  display  Bebas Neue (OFL): page titles, big dates and numbers, act names
    //  body     Space Grotesk (OFL): everything you read: names, sentences, fields, buttons
    //  mono     Space Mono (OFL, Space Grotesk's sibling): small labels, times, counts, ">_" heads
    // All bundled in qml/fonts/, so every machine renders the same thing.
    property FontLoader bebasLoader: FontLoader { source: "../fonts/BebasNeue-Regular.ttf" }
    property FontLoader groteskLoader: FontLoader { source: "../fonts/SpaceGrotesk-Regular.ttf" }
    property FontLoader groteskMedium: FontLoader { source: "../fonts/SpaceGrotesk-Medium.ttf" }
    property FontLoader groteskBold: FontLoader { source: "../fonts/SpaceGrotesk-Bold.ttf" }
    property FontLoader monoLoader: FontLoader { source: "../fonts/SpaceMono-Regular.ttf" }
    property FontLoader monoBold: FontLoader { source: "../fonts/SpaceMono-Bold.ttf" }
    property FontLoader pixelLoader: FontLoader { source: "../fonts/PressStart2P-Regular.ttf" }
    readonly property string bebas: bebasLoader.status === FontLoader.Ready ? bebasLoader.font.family : "Impact"
    readonly property string display: skin === "pixel" ? (pixelLoader.status === FontLoader.Ready ? pixelLoader.font.family : "Courier New")
                                    : bebas
    // the pixel font is wide: display text shrinks by this in the 8-bit skin
    readonly property real displayScale: skin === "pixel" ? (pixelLoader.status === FontLoader.Ready ? 0.42 : 0.8) : 1.0
    readonly property string mono: monoLoader.status === FontLoader.Ready ? monoLoader.font.family : "monospace"
    readonly property string body: skin === "pixel" ? mono
                                 : (groteskLoader.status === FontLoader.Ready ? groteskLoader.font.family : "sans-serif")

    // type scale (px): use these, not new numbers
    readonly property int fsMeta: 11      // mono labels, timestamps, counts
    readonly property int fsSmall: 12     // secondary lines
    readonly property int fsBody: 14      // default reading size
    readonly property int fsLead: 16      // row titles, intro lines
    readonly property real track: 1.4     // letter-spacing for uppercase mono labels
    // spacing scale (px): 4-based
    readonly property int s1: 4
    readonly property int s2: 8
    readonly property int s3: 12
    readonly property int s4: 16
    readonly property int s5: 24
    readonly property int s6: 32

    // ── language: English or European Portuguese (lib/i18n.js), switched top right, remembered ──
    property Settings langStore: Settings { category: "freequencies"; property string lang: "en"; property string skin: "classic" }
    readonly property string lang: langStore.lang
    function setLang(l) { langStore.lang = (l === "pt" ? "pt" : "en") }
    // t("Save") / t("%1 events", [n]): the text in the chosen language. Bindings that call it
    // re-evaluate when the language changes (it reads `lang`).
    function t(s, args) {
        var out = (lang === "pt" && I18n.PT[s] !== undefined) ? I18n.PT[s] : s
        if (args) for (var i = 0; i < args.length; i++) out = out.split("%" + (i + 1)).join(String(args[i]))
        return out
    }
    // Web links (ADR 0019): Basecamp views can't always open the browser themselves, so the view
    // sets `opener` to a function that asks freequencies_core (0.5.0+) and falls back to Qt + copy.
    property var opener: null
    function openLink(u) { var x = String(u || "").trim(); if (!x) return; if (opener) opener(x); else Fq.openLink(x) }
    // Dates and times with weekday / month names in the chosen language.
    readonly property var loc: Qt.locale(lang === "pt" ? "pt_PT" : "en_GB")
    function fmtDate(d, f) { var x = d instanceof Date ? d : new Date(d); return lang === "pt" ? x.toLocaleDateString(loc, f) : Qt.formatDate(x, f) }
    function fmtDateTime(d, f) { var x = d instanceof Date ? d : new Date(d); return lang === "pt" ? x.toLocaleString(loc, f) : Qt.formatDateTime(x, f) }
    function fmtTime(d, f) { var x = d instanceof Date ? d : new Date(d); return lang === "pt" ? x.toLocaleTimeString(loc, f) : Qt.formatTime(x, f) }
}
