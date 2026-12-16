# ADR 0023: Promo for artists

Status: proposed · 2026-12-16 · `freequencies_ui` 0.23.0 (no core change)

## Context

Promo (Asset creator + Campaign planner, ADR 0018) was built around a promoter's night: announce,
line-up, artist cards, timetable, tickets. Artists in the scene need the same help for their own
news (tour dates, a show they play at someone else's night, a release, a new mix, open dates for
bookings) and should find the app as useful as promoters do.

## Decision

- Promo has two sides, **Promoter | Artist**, one switch at the top of both Asset creator and
  Campaign planner. The side and your artist name are kept on this computer (Settings), never
  shared.
- **Asset creator, Artist side**: templates Tour dates, Playing at, Release, Out now, New mix,
  Bookings open, Thank you (`promo.js` `ARTIST_TEMPLATES`, `fillArtist`, `captionArtist`).
  Your dates come from upcoming events with your artist name on the line-up, plus dates typed
  one per line (`parseDates`: "28/01 Lisboa, Desterro"). Release kind: single / EP / album /
  mixtape. Photo of you is kept like the other promo photos. Words on the image in PT or EN.
- **Campaign planner, Artist side**: the event is your release day, a show you play, or the first
  date of a tour; `artistCampaign(kind, …)` dates each post back from it (release T-28 … T+7;
  show T-14 … T+1; tour: announce T-30, then a this-week post and tonight story per date, recap
  after the last one). Same storage as before (ext kind `post` on the event), same squeeze when
  the event is close, stages already planned are skipped.
- Promoter side is unchanged.

## Next for artists

Ideas 1–4 were chosen and built as the Artist kit (ADR 0024); 5 was declined.

1. Artist profile / EPK page from the Artist pool entry: bio, photos, links, tech rider, fee
   range, exported as one PDF/link to send to promoters.
2. "My bookings": the artist's view of every night they're on, with the deal (For the artist tab)
   and what's still to send (rider, invoice, travel).
3. Availability: mark free/blocked dates, feeding the Bookings open template and "when can you?"
   polls.
4. Invoices / recibos verdes reminder from the deal (IRS withholding already computed).
5. Reports for artists: shows per year, cities, earnings, for funding applications.

## Consequences

Posts and images stay local or in the event's calendar as before; nothing new is shared. An
artist without their own calendar can still make images; planning posts needs an event they can
edit (a release can be added as an event in their own calendar).
