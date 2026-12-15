# 0014. Type and lines: three bundled faces, two line weights, one spacing scale

Status: proposed · 2026-12-15

## Why

After the design pass (ADR 0012) the app still felt "off, not flowy": fonts, lines and layout
didn't glue together. The main cause: the body face (FT88 Serif) was never bundled, so every
label, sentence, button and field fell back to whatever system monospace the machine had, next to
Bebas Neue headings. On top of that: about ten different text sizes (10–18 px) used side by side,
every list row and calendar cell drawn as its own outlined box with a gap, a 4 px colour bar on
each row, a greenish tint on all text, and a solid red HELP block competing with + Event.

## Decisions

- **Three faces, each with one job, all bundled (SIL OFL) in `qml/fonts/`:**
  - *Bebas Neue* (`Fq.display`, `DText`): page titles, big dates and numbers, act names.
  - *Space Grotesk* (`Fq.body`, `FText`): everything you read: names, sentences, fields, buttons' neighbours.
  - *Space Mono* (`Fq.mono`, new `MText`): small labels, times, counts, tabs, buttons, `>_` heads.
    Space Mono and Space Grotesk are siblings, so the pair reads as one voice.
- **Type scale** in `Fq`: `fsMeta` 11, `fsSmall` 12, `fsBody` 14, `fsLead` 16; uppercase mono
  labels are tracked by `Fq.track`. **Spacing scale** `Fq.s1`–`s6` (4, 8, 12, 16, 24, 32).
- **Two line weights:** `Fq.line` (hairlines between things) and `Fq.rule` (outlines of fields,
  buttons, frames). Lists are rows on hairlines, not stacked boxes; the month grid is one ruled
  grid (cells share their lines); night cards are a wash of their own colour with a 2 px edge.
- **Palette (Classic):** near-black ground, bone-white text, neutral greys; lime stays the one
  accent. 8-bit is now on an off-white ground (navy ink, magenta and teal accents) and uses
  Space Mono for body text.
- HELP is an outlined red button (fills on hover): still the only red thing in the header, no
  longer louder than + Event. Dialogs: dark frame, lime top rule, mono title bar.

## Not done (next)

Views not touched here still set their own `font.pixelSize` numbers; move them to the scale as
each view is next worked on. FT88 Serif is dropped: it isn't on an official source we can fetch
from, and Space Grotesk + Mono cover its job.
