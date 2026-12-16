# 0020. Reports for a Lisbon collective, and funding suggestions you add as your own

Status: proposed · 2026-12-15 · `freequencies_ui` 0.21.0 (with ADR 0019)

## Why

Reports had a year summary, a list of events and the city's weekends. After the deal calculator
moved to each booking (ADR 0018) it felt thin. A small underground collective in Lisbon asks
other questions: where did the money come from (tickets, bar, Câmara, DGArtes) and where did it go,
were the nights full, are artists paid and is the line-up varied, which venues work, and what do I
paste into the DGArtes / Câmara / EGEAC report.

## What

Six tabs, one question each (lib `reports.js`, pure, tested):

- **Year**: events, people, average fill, result; *Money in* and *Money out* by kind, sorted from
  the words in budget labels (PT and EN: "apoio", "bar", "sala", "som", "cartaz"…; artist fees and
  tickets count by themselves); events that covered their costs, cost per person, average paid
  ticket, share of income from grants; people per month. One hue per list, labels in text colour.
- **Events**: as before, plus fill and number of artists.
- **Artists**: different artists, share of bookings paid, average fee, total paid, a nudge when
  bookings have no fee; the booking tick-boxes (Lisbon-based, women and non-binary, first time);
  artists booked 3+ times ("room for someone new?"). Self-description comes only from the artist
  pool, matched by name, and is only ever counted; counts under 3 show as "fewer than 3".
- **Venues**: events, people per night, fill and result per venue; capacity from the event's
  tickets or the Network venue directory.
- **For funders**: the indicators activity reports ask for, *Copy for an application* (text) and
  *Copy the list of activities* (CSV: date, event, venue, type, audience, capacity, free, access,
  artists, fees, income, costs, result).
- **Lisbon**: the next weekends, unchanged.

Funding library → Funding links shows **suggestions** (RAAML / Câmara de Lisboa, DGArtes Apoio às
Artes, Fundação GDA criação e produção, SPA Fundo Cultural), addresses checked live. They are not
entries: *+ add* opens the form prefilled, and saving makes it the person's own entry (their
address as author), which they can edit or remove like anything else. A suggestion disappears
once its address is in the library. Funding entries also get edit / remove (and organiser remove).

## Not done

- No file export: the table goes to the clipboard for a spreadsheet.
- Budget lines have no category field; sorting by words can misplace a line (it goes to Other).
