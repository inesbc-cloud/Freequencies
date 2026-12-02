# 0012. Design pass: four tabs, one accent, quieter controls

Status: proposed · 2026-12-02 · 0.14.0

## Why

A review of every screen (both skins) found the app "not quite there" for one main reason:
everything had the same weight. Tabs, filters, chips, buttons and links were all the same thin
outlined box; lime green was the primary action, every selection, every heading, every link and
the "confirmed" status at once; the header carried eight buttons; the calendar showed three rows
of filter chips above the grid. Pages were either crowded or half empty, text ran 1,400px wide,
and some labels were internal jargon ("Other Scala calendars", "Identities", "debug").

## Decisions

- **Navigation: four tabs.** Home · Events · Promo · Community. Events has a second row
  (Calendar · Production · Reports), Community too (Network · Resources). Text tabs with a lime
  underline (`fq/NavTab.qml`); the header's second row comes from `Header.subTabs`.
- **One accent, used sparingly.** Lime is for the one main action (+ Event), the current
  selection and "confirmed". Page titles and section labels are neutral. Other people's public
  listings have their own token, `Fq.listing` (pink in Classic, orange in 8-bit: it no longer
  collides with 8-bit's pink "confirmed").
- **Quieter controls.** Chips have no outline when off (a soft fill), and fill when on.
- **HELP moves into the header** (always one tap away, never over content). The skin switcher
  stays bottom right, as small dimmed text.
- **Calendar filters fold away** behind one "Filters" button (with a count when any is on);
  the status colour key stays visible.
- **Readable widths.** Network and Reports cap at 1,080px, Resources at 960px, Home at 1,280px,
  centred.
- **Plain words.** "Other calendars", "Join with a link", "Who you are"; the diagnostics link is
  now Ctrl+Shift+D.

## Bugs fixed alongside

Promo listed our own public copies as duplicate events, and put the event's details after six
rows of style options; Home missed overdue tasks on past events (so it disagreed with the
header); Production listed every past event as "no plan yet" (and dropped recurring series);
dates were typed and shown as 2026-12-17 — they now take and show 17/12/2026 everywhere (stored
as before).

## Not done (next)

Production inside each event rather than a list of its own; a first-run setup (collective name,
join Lisboa, modules on/off); a single bundled body typeface.
