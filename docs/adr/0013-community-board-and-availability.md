# 0013. Community board, "when can you?" polls, same-week notes, weather

Status: proposed · 2026-12-03 · 0.15.0

## Why

A review of the feature wish list (tasks, repeats, shared calendars, notes, files, public/private,
search, clashes, availability, weather, map, mobile, analytics, duplicate, comments, push, posters,
a community forum) found most of it already built on the desktop (🧪 in the roadmap). Three gaps
fit the current architecture with no new module and no server:

1. A **community board**: people looking for bandmates, selling or buying gear, offering a space,
   and non-money exchanges ("I'll play a DJ set at your party, you do the decor at mine").
2. **Availability polls** ("when can you?"): list a few dates or slots, everyone ticks free / maybe.
   Like a group scheduler, but at the slot level, on the event or for the whole scene.
3. **Same-week notes**: the same artist or named crew on another night in the same Monday–Sunday
   week, and anyone on 3+ nights in one month. Softer than a clash, not counted in the ⚠ marks.

## Decision

All Scala ext items; nothing new in the core.

| Kind | Where | What |
|---|---|---|
| `post` | Network anchor | `{ type, topic, title, text, offer, want, price, contact, until, status }`; type is Looking for / Offering / Selling / Buying / Swap; topic is Band / project / Gear / Skills / Space / Other; status Open / Done; past `until` counts as done |
| `answer` | Network anchor | `{ post, text }`, a reply under a post (author can remove it) |
| `avail` | any event or the Network anchor | `{ q, options: [..≤21], closes }` |
| `avail-ans` | same | `{ avail, name, yes: [i], maybe: [i] }`; newest per person counts; the name is remembered on this computer |

The board is the first tab of Network ("Notice board"), with kind and topic filters and the same
search box. "When can you?" sits under Polls in the event panel and in Network → Polls.
Logic in `fq/lib/network.js` (`boardOf`, `answersOf`, `availTally`, `availCycle`) and
`fq/lib/clashes.js` (`busy`, `busyLine`); tests in `test/community.test.mjs`.

## Weather (added in the same release)

Every night in the next 16 days shows its forecast in the event panel (indoors too: queues, load-in,
turnout): sky, temperature range, rain chance and amount, wind, hour by hour. Heads-ups for rain
(50%+ or 2 mm+), wind (40 km/h+), heat (35°C+), cold (5°C or less) and storms; they are louder (⚠)
on outdoor nights, meaning tagged "outdoor" / "open air", or the venue is marked outdoors in the
directory. The place is the venue's optional coordinates (new `coords` and `outdoor` fields on
`venue`), else Lisbon.

`freequencies_core` 0.2.0 gets `fetchWeather(lat, lon)`: Open-Meteo (free, no key), the URL built in
C++ from two validated numbers. The view caches each place's forecast on this computer (Settings,
never in Scala) and refetches after 3 hours. Logic in `fq/lib/weather.js`, tests in
`test/weather.test.mjs`.

0.15.1: the month and week grids show each day's Lisbon forecast (icon and high, amber when rain is
likely; hover for the range and rain chance), 08:00 to midnight, for the next 16 days.

## Press list (0.15.2)

Network gets a **Press** tab: media contacts (`media` on the Network anchor: name, outlet, role,
beats, work contact, city, languages, notes, and a required `source`: public work contact / they
agreed / they asked). Members only: it lives in the Lisboa calendar (joined by invite link) and is
never part of a public copy. Each entry says where it came from (GDPR: lawful source, easy removal);
whoever added an entry can edit or remove it.

## Not now, and why

- **Map of venues**: each venue already links to OpenStreetMap; an embedded map needs Qt Location
  and tiles on Basecamp, untested there.
- **Push notifications**: needs a Logos Messaging topic per calendar and Android background work.
- **Android**: these kinds need readers on Android before they count as done (#28).
