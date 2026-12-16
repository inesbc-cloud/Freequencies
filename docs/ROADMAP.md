# Roadmap

Four steps, in order (see [ADR 0001](adr/0001-architecture.md)). Every feature ships on both
Basecamp (desktop) and Android before it counts as done.

Legend: ✅ done · 🔨 in progress · ⬜ not started · 🧪 built, awaiting review/device test

## 1. Scala as the spine (in [vpavlin/scala](https://github.com/vpavlin/scala), merged to `main`)

Already in Scala before this project: month/week/day views, text search, duplicate, drag to
move, custom fields with badges, RSVP, owner/editor/viewer and Closed/Open/Collaborative.

| Feature | Mobile | Desktop | Notes |
|---|---|---|---|
| Clash warnings (overlapping events in a calendar) | 🧪 | 🧪 | `d93cc4e`; tests in `mobile/test/clashes.test.mjs` |
| Filter by field value and date range | 🧪 | 🧪 | `33d17fd`; enum/yes-no fields, presets; tests in `mobile/test/filters.test.mjs`. Core `searchEvents` unchanged (title/description/location only) |
| Comments per event (Scala ADR 0024, on ADR 0021 `ext` events) | 🧪 | 🧪 | both folds + parity fixtures; core `postExt`/`deleteExt`; Freequencies reads the same items |
| Poster thumbnails from image attachments | ⬜ | ⬜ | phones can fetch but not upload attachments yet |
| Desktop reminders follow each event's reminder setting | n/a | 🧪 | `66a5011`; the in-app banner used to fire 15 min before every event |
| Hardening: core reads other members' data with `json::value()` (throws on a wrong type) | ✅ | ✅ | typed reads in both folds + malformed parity fixtures; every read in `scala_impl.cpp` converted (`scala` 0.12.2); malformed catch-up frames dropped (0.12.3) |
| Public "community" tier | ⬜ | ⬜ | needs a key-publishing design first |

**Released (2026-10-10):** desktop `scala` 0.12.2 + `scala_ui` 0.12.1 (Linux x86_64, Linux ARM64, macOS)
on apps.vpavlin.xyz and freequencies.vpavlin.xyz; Android 0.9.118 (vc139) on both F-Droid repos.
`scala` 0.12.3 (catch-up frame guard) is in testing.

## 2. Link the modules we have

| Feature | Status | Notes |
|---|---|---|
| Kith: artists from a Kith book; line-up, set times and fees per night (ADR 0004) | ✅ | fees live on the night, not on the contact; Android uses [kith-sdk](https://github.com/vpavlin/kith-sdk) |
| KYM: a budget per night, linked to the event id | ⬜ | design proposed in ADR 0006; needs budget-scoped calls in KYM |
| WhisperBox forms: artist booking requests, crew sign-up, guest lists, feedback (ADR 0005) | ✅ | desktop `freequencies_ui` 0.3.0 (needs `whisperbox_core` 0.4.2); Android 0.3.0 on whisperbox-sdk. Phone test of forms pending |

**Released (2026-10-10):** desktop `freequencies_ui` 0.3.0 (needs `scala` 0.12.2 + `kith` 0.3.2 + `whisperbox_core` 0.4.2)
and Android 0.3.0 (vc3) on [freequencies.vpavlin.xyz](https://freequencies.vpavlin.xyz). `freequencies_ui` 0.3.1 is in testing.

## 3. New modules

| Module | Status |
|---|---|
| Crew: roster, assignments, "I'm here" check-in | 🧪 roles, call times, open slots and check-in per night ([ADR 0007](adr/0007-crew-on-the-night.md)); desktop `freequencies_ui` 0.4.0 + Android 0.4.0 in testing |
| Gear: inventory, per-event checklist | ⬜ |
| Tasks: lists, deadlines (as Scala events), reminders | ⬜ |
| Availability polling | 🧪 desktop "when can you?" polls (ADR 0013); Android ⬜ |

## 4. Freequencies itself

| Feature | Status | Notes |
|---|---|---|
| Desktop app `freequencies_ui` (ADR 0002): nights board, night panel, new night, "Use for Freequencies" | ✅ | public, Linux x86_64/ARM64 and macOS |
| Nights board = the Lanes view (columns by venue / status / calendar) | ✅ | in `freequencies_ui`; logic from `prototypes/lanes` |
| Android app (ADR 0003): list board, night sheet, new night, calendars (create / join / Use for Freequencies) | ✅ | public F-Droid repo; arm64; needs the Loam app |
| Event page linking artists, crew, budget, tasks, gear | ⬜ | |
| "Same artist booked twice" warnings | ✅ | same Kith contact (or name) on overlapping or same-day nights; `mobile/src/app/lineup.ts` |
| Analytics (events per month, attendance, revenue) | ⬜ | |
| Integrations: tickets, weather, venue maps | 🔨 | weather 🧪 (ADR 0013); venue map 🧪 (ADR 0015); tickets ⬜ |
| Public copy of a night for attendees, kept in step automatically ([ADR 0008](adr/0008-public-copy-of-a-night.md)) | 🧪 | desktop `freequencies_ui` 0.5.0 (needs `scala` 0.12.4) + Android 0.5.0 in testing |

## 5. Track A on the desktop: Freequencies rebuilt on Scala's app ([ADR 0009](adr/0009-desktop-on-scala-and-track-a-data.md))

`freequencies_ui` 0.7.0 is a fork of Scala's own view, built one issue at a time
([docs/issues](issues/README.md)). 🧪 = built and checked in the offscreen preview and by Node tests,
not yet on real Basecamp (issue #29); none counts as done until Android reads it too (issue #28).

| Plan item | Issue | Desktop |
|---|---|---|
| Freequencies look (Bebas Neue + Space Grotesk + Space Mono, acid green, ruled grid; ADR 0014) | #3 #4 | 🧪 |
| Month / week / day (Scala's), board, timeline | #6 #9 #23 | 🧪 |
| Drag & drop (grid, week, board lanes) | #7 #9 | 🧪 |
| Colour by status / type / venue / calendar; status badges | #6 #8 | 🧪 |
| Night panel: status, venue, type, notes, repeats, duplicate | #8 #22 | 🧪 |
| Line-up from Kith; crew and check-in | #10 #11 | 🧪 (data as Android 0.5) |
| Tags; tickets; poster; files members-only / community | #12–#15 | 🧪 |
| Tasks with deadlines; gear; budget; social planner | #16–#19 | 🧪 |
| WhisperBox forms; public copy (golden-tested against Android) | #20 #21 | 🧪 |
| Search and filters; clash warnings | #24 #25 | 🧪 |
| Venues; analytics | #26 #27 | 🧪 |
| Quick new night (name, date, venue, times, line-up; optional kind, audience, tickets, age, access, link) and a Details section; ext kind `details` | — | 🧪 |
| Sections: Home (what needs you) · Calendar · Production · Funding · Venues · Analytics ([ADR 0010](adr/0010-promoters-workspace.md)); since ADR 0018 the plan opens from the event | — | 🧪 |
| Production: plan per night by format (8 promoter formats, T-minus timeline, team, venue & ops, hospitality, suppliers, run of show, risks, debrief, custom modules; the night's line-up/crew/budget/tickets/posts/gear as modules), after Louisa Prog's INTERSECT production office; ext kinds `prod-plan` / `prod-row` | — | 🧪 |
| Promo studio: posts and stories from a night's data (announce, line-up, artist cards in a batch, timetable, countdown, tickets, thank you), Feed 4:5 / square / story, EN/PT, your own logo, photos stay on the computer, PNG export; "plan the campaign" dates every post in the social planner | — | 🧪 |
| Lisboa: a shared community calendar for every collective's public events; public listings (pink, read-only) from Luma's official Lisbon feed, fetched every hour by each install through the new `freequencies_core` module (views have no network); RA and Shotgun asked for feeds | — | 🧪 |
| English / Portuguese (Portugal) switch, top right: every screen, dates, Home messages and new Production plans; one table (`fq/lib/i18n.js`, ~950 entries) | — | 🧪 |
| Phase 3 ([ADR 0011](adr/0011-phase-3.md)): tabs Network · Resources · Reports; Reports (event results, collective year with funder numbers, city pulse); deal calculator; co-promotion settlement; Network (venue directory, gear library with borrow requests, crew pool, polls); Resources (legal toolkit — draft under legal review —, help numbers, inspections log, lessons learnt, funding); skins Classic / 8-bit (Rave dropped); all EN/PT | — | 🧪 |
| Design pass ([ADR 0012](adr/0012-design-pass.md)): four tabs (Home · Events · Promo · Community), one accent, quieter chips, HELP in the header, calendar filters folded, readable widths, plain words; Promo/Home/Production/date fixes | — | 🧪 |
| Funding library: winning applications with documents, links to funders and open calls; its own "Funding library" calendar (marker field `fq_funding`, one anchor event), ext kinds `fund-app` / `fund-link` | — | 🧪 |
| Community board in Network (looking for / offering / selling / buying / swaps, replies), "when can you?" availability polls (event and Network), same-week and busy-month notes for artists and crew, weather forecast on every night in the next 16 days via `freequencies_core` 0.2.0 / Open-Meteo, louder for outdoor nights ([ADR 0013](adr/0013-community-board-and-availability.md)); ext kinds `post` / `answer` / `avail` / `avail-ans` | — | 🧪 |
| Basecamp 0.4 (0.4.1): both modules build with logos-module-builder 0.4.0 (Basecamp 0.4's protocol and Qt SDK); `freequencies_ui` 0.16.0 + `freequencies_core` 0.3.0; QML imports checked against Basecamp's new Qt-module allowlist; install through *Install local package*, since Basecamp now refuses hand-edited installs | — | 🧪 |
| Inclusive artist pool (artists add themselves, consent required, optional self-description, fair daily order, local shortlist, "where to start"), venue map (offline, Tejo outline, nights per venue), alerts under the header (comments, replies, borrows, poll answers, new events, tasks due) and desktop notifications via `freequencies_core` 0.4.0 `notify` ([ADR 0015](adr/0015-artist-pool-map-alerts.md)); ext kind `pool`; `freequencies_ui` 0.17.0 | — | 🧪 |
| Promo in two tabs ([ADR 0016](adr/0016-promo-assets-and-campaigns.md)): Asset creator (four folding steps, caption to copy EN/PT) and Campaign planner (run-up strip, phases, every channel a DIY night uses, late/next, this fortnight across events, "make it →"); design system ([ADR 0014](adr/0014-type-and-lines.md)); `freequencies_ui` 0.18.0 | — | 🧪 |
| Joining by invite only: one code per person (Member / Organiser, runs out in 1–30 days, covers every collective calendar), shared invite list with withdraw, People with names, old share link removed, Open calendars flagged, "here without an invite" ([ADR 0017](adr/0017-invite-only-joining.md)); ext kinds `invite` / `joined` on a members anchor; released together with the two rows above as `freequencies_ui` 0.19.0 + `freequencies_core` 0.4.0. Android: reads codes ⬜; key rotation needs Scala ⬜ | — | 🧪 |
| Tidy-up ([ADR 0018](adr/0018-tidy-up.md)): the plan opens from the event (Production tab gone, no duplicate line-up/crew/budget/tickets/gear/files/posts lists), artist picker waits for typing and searches Kith + Artist pool, deal & tax per artist with Promoter / Artist tabs (IVA, IRS withholding, agent, take-home), posts only in Campaign planner, Network in six tabs (People = artists + crew, Venues = list + map, one "+ Poll"), calendar Month · Week · Board; `freequencies_ui` 0.20.0 | — | 🧪 |
| Your own entries ([ADR 0019](adr/0019-own-entries-links-identity.md)): edit / remove on everything you added in Network and the artist pool, "Only mine", organisers can remove duplicates and spam, "maybe added twice" hints for pool entries and events, Delete on the event panel; web links open through `freequencies_core` 0.5.0 `openLink` (copied as a fallback); identity tag "Marginalised communities" replaces the race and origin tags; `freequencies_ui` 0.21.0 | — | 🧪 |
| Reports for a Lisbon collective ([ADR 0020](adr/0020-reports-for-lisbon.md)): Year (money in/out by kind, fill, break-even, months), Events, Artists (fees, tick-boxes, pool self-description counted only, under 3 hidden), Venues, For funders (text + activity table CSV), Lisbon; funding-link suggestions (RAAML, DGArtes, GDA, SPA) added as your own entries | — | 🧪 |
| Privacy ([ADR 0021](adr/0021-privacy-and-security.md)): PRIVACY switches (web pictures wait for a click, weather rounded to ~1 km and optional, Luma auto-update optional, notifications without details), plain "who sees what". Upstream: key rotation, per-group visibility, erasure ⬜ | — | 🧪 |
| Photos, careers, ideas, Trocas ([ADR 0022](adr/0022-photos-careers-ideas-trocas.md)): Promo photos copied into a local folder (HEIC → JPEG, `freequencies_core` 0.6.0 `importImage`); Emerging / Veteran from "playing since" in the pool, ticks per booking, counted in Reports; Network tabs "Ideas for the app" (one vote each, organisers mark Planned / Done) and "Mutual aid / Trocas" (offers & needs without money + gear to lend); "copy link" next to web links; `freequencies_ui` 0.22.0 | — | 🧪 |
| Promo for artists ([ADR 0023](adr/0023-promo-for-artists.md)): Promoter / Artist switch in Asset creator and Campaign planner; artist templates (tour dates, playing at, release, out now, new mix, bookings open, thank you) and run-ups for a release, a show or a tour; `freequencies_ui` 0.23.0 | — | 🧪 |
| Artist kit ([ADR 0024](adr/0024-artist-kit.md)): EPK (text or A4 PNG, from your pool entry), My month (shows with fees, free days with the fee you ask, busy days, totals), recibos verdes reminders with IRS withholding; kept on this computer; `freequencies_ui` 0.23.0 | — | 🧪 |
| Android readers for the new kinds | #28 | ⬜ |
| Test pass on real Basecamp | #29 | ⬜ |
| Not planned yet: server push (alerts need Basecamp open), tiled street map, ticketing API | — | ⬜ |

