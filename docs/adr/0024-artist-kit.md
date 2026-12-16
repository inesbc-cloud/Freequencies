# ADR 0024: Artist kit — EPK, my month, recibos verdes

Status: proposed · 2026-12-16 · `freequencies_ui` 0.23.0 (no core change)

## Context

After ADR 0023 (Promo for artists) Ines chose what to build next for artists: an EPK, their dates
and free dates with fees so they see their month, and recibos verdes reminders (no artist reports).

## Decision

A third Promo sub-tab, **Artist kit** (`fq/views/ArtistKitView.qml`, logic in `fq/lib/artist.js`):

- **My month**: a Monday-first month grid. Each day is a show (fee and status: confirmed or being
  talked about), free (with the fee you ask) or busy. Totals of confirmed and talked-about fees,
  shows and free days ahead. Shows come from events with your artist name on the line-up (fee and
  status from the booking) plus shows you add here. The free days become the Bookings open image
  (ADR 0023) or are copied as text.
- **Recibos verdes**: one per confirmed paid show that has happened; late a week after the show.
  IRS withholding 23% / 25% abroad / 0%, with what you get. Tick when issued. Not tax advice.
  The sub-tab shows how many are still to issue.
- **EPK**: name, pronouns, base, sounds, bio EN/PT, where to listen, links, press, tech rider,
  fee, bookings contact; starts from your Artist pool entry. Copy as text (EN/PT) or save an
  A4 one-sheet PNG with your photo (`EpkSheet.qml`).

Everything is kept on this computer (Settings `freequencies-artist-kit`): fees, free days and
receipts are private and never synced; only what you copy or save leaves the app.

## Consequences

An artist who also organises can use both sides. Fees typed here don't reach the promoter's
deal; the booking's own fee does come in. Moving the kit between computers needs a later
export/import (or a private calendar), not done yet.
