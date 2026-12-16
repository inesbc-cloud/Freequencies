# 0015. Inclusive artist pool, venue map, alerts and desktop notifications

Status: proposed · 2026-12-15 · `freequencies_ui` 0.17.0, `freequencies_core` 0.4.0

## Why

Three gaps left from the wish list after ADR 0013: promoters who want a more varied line-up don't
know where to start; there's no map of where things happen; and nothing tells you when someone
comments on your night, replies to your post or asks to borrow your gear unless you go and look.
ADR 0013 parked the map (no Qt Location on Basecamp) and push (no server, no Messaging topic). This
ADR does both within those limits.

## Decision

### Artist pool (Network → Artist pool)

A new ext kind `pool` on the Network anchor (Lisboa calendar, members only):
`{ name, pronouns, does: [..], genres, based, links, contact, fee, open: [..], gigs, self: [..], words, access, consent: [..], updated }`.

- **Artists add themselves.** The form asks people to add themselves, not someone else, and needs
  an explicit consent tick ("This is me, and promoters may contact me about gigs"). Entries without
  it are never shown. Scala lets only the author change or remove an item, so nobody can edit
  someone else's entry or label them.
- **Self-description is optional, plural and chosen.** `self` is a fixed list (woman, non-binary,
  trans, queer, Black, person of colour, Roma, migrant/diaspora, disabled, neurodivergent,
  working-class background, over 40); nothing is pre-ticked and nothing ticked means nothing stored.
  There's also a free "in your own words" box. Some of these are special-category data under the
  GDPR, so the basis is the person's own explicit consent, the audience is limited to Lisboa members,
  it never goes into a public copy, and removing yourself is one click.
- **Filters only use what people shared**: what they do, experience (just starting → touring), what
  they're open to (incl. mentoring and being mentored), and how they describe themselves. Counts
  show next to each filter.
- **A fair order**: entries are shuffled once a day (seeded by the date), not alphabetical, so the
  same names aren't always on top. Entries not confirmed for 12 months go last, marked.
- **A shortlist** (☆) is kept on this computer only.
- **"Where to start"**: six practical points (book more than one person, same pay for the same slot,
  plan for access needs, real slots and mentoring for newer artists, a safer-space policy, never
  label anyone) and links to female:pressure, Keychange and shesaid.so.

Logic in `fq/lib/pool.js` (`entries`, `facets`, `stale`, `mine`), spec in `network.js` `SPECS.pool`.

### Map (Network → Map)

Directory venues with coordinates (the `coords` field from ADR 0013) drawn on a plain projection
with a ruled ~1 km grid and a rough outline of the Tejo, so it works offline and needs nothing
beyond QtQuick (Canvas). No tiles: Basecamp has no Qt Location and views have no network. Pins grow
with the number of nights in the next 7 / 30 days (cancelled ones left out); click a pin for its
nights and an OpenStreetMap link; the side list shows what's coming up, plus venues still missing
coordinates. Labels are decluttered (busiest first). Logic in `fq/lib/map.js`.

### Alerts and desktop notifications

There's still no push service, but every member's install syncs the same Scala data. So each
install works out **its own** alerts after every refresh (`fq/lib/alerts.js`) and nothing is sent
anywhere:

| Kind | When |
|---|---|
| night | someone else added an upcoming event in a calendar I'm in |
| comment | a comment by someone else on an event I added or commented on |
| task | a task due in the next 24 hours |
| board | a reply to my board post |
| gear | a request to borrow my gear; an answer to my borrow request |
| poll | an answer to a poll or "when can you?" I created |

Each alert has a stable key; what I've seen is kept on this computer (Settings `freequencies-alerts`).
In the first two minutes after the first run everything counts as seen, so a new install isn't
flooded. **ALERTS n** in the header opens the list (newest first, last 30 days); opening it marks
all read. Each kind can be turned off.

`freequencies_core` 0.4.0 adds `notify(title, body)`: macOS Notification Centre through
`osascript`, Linux through `notify-send`. The text is passed as program arguments (no shell, no
script built from it), control characters are dropped, both parts are cut short, and at most 10 go
out a minute. The view sends at most three per refresh plus an "and N more", and event reminders
(the "starting soon" banner) go there too, once per occurrence. With an older core the alerts stay
in the app.

## Limits

- Alerts arrive only while Basecamp is open; there's no server to wake a closed app.
- The map is for orientation, not navigation: the river is a rough line and there are no streets.
- Android readers for `pool` and the alerts are still to do (#28).
