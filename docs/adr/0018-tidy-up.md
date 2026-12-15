# 0018. Tidy-up: the plan lives in the event, deals per artist, fewer tabs

Status: proposed · 2026-12-15 · `freequencies_ui` 0.20.0

## Why

A review of every feature with the person who runs the collective found clutter and doubles:

- An event opened from the calendar already holds its line-up, crew, budget, tickets, gear and
  files. Production showed the same lists again (same data) next to the format plan, so it was a
  second door into the same event, and the event had no way back to its plan.
- Adding an artist listed the first 12 contacts of *every* Kith book, alphabetically, before anything
  was typed. Kith books hold everyone, not only artists, so strangers sat on top of the picker.
- The deal calculator lived in Reports (tied to nothing) and inside Production's budget module,
  never where a deal happens: on a booking. It only showed the promoter's side, with no tax.
- Social posts could be listed in three places (the event, Production's Comms, Campaign planner).
- Community → Network had eight sub-tabs; polls and "when can you?" were two buttons and two lists.
- The calendar had five view modes; Day and Timeline weren't used.
- Two old screens (Venues, Analytics) were no longer reachable.

## Decisions

- **The plan opens from the event.** A *Plan* section in the event shows the format, progress and
  the next milestone, with "open plan →" / "make a plan →". The plan page shows only the plan's own
  modules (brief, timeline, team, venue & ops, hospitality, suppliers, run of show, risks, sessions,
  tour, donors, debrief, custom) with "← back to the event". Events' second row is Calendar ·
  Reports. Old plans keep their section modules in `prod-plan.modules`; they just aren't shown
  twice (`Production.planModules`).
- **Artist picker waits for typing** and searches Kith contacts and the Artist pool (pool names in
  their own row; a pool pick is a plain name, not a Kith link).
- **Deal & tax on the booking.** "Deal & tax" in the booking dialog opens the calculator for that
  artist, in two tabs: *For you* (fill table, break-even, what the artist really costs you, what you
  withhold) and *For the artist* (fee → IVA → IRS withheld → agent → own costs → take-home). ext
  kind `deal` gains `booking`, `iva`, `ivaBack`, `wht`, `agent`, `acosts`; one deal per booking
  (newest wins per booking); an old event-wide deal is the starting point. Portuguese defaults are
  editable and labelled as such (IVA exempt under CIVA art. 9 n.º 15 for an artist playing
  directly for a promoter, or art. 53; 23% otherwise. IRS withholding 23% category B, 25% non-
  residents; none when exempt or the payer has no organised accounting). "Use as the booking's fee"
  copies the result into the booking. Removed from Reports and from the plan.
- **Posts live in Promo → Campaign planner** only; the event keeps its one-line summary and link.
- **Network in six tabs:** Notice board · People (Artists | Crew) · Venues (List | Map) · Gear ·
  Press · Polls. One "+ Poll" (and "+ poll" in an event) asks "vote on options" or "find a date".
- **Calendar views:** Month · Week · Board. Day and Timeline are hidden; their code stays.
- `fq/views/VenuesView.qml` and `fq/views/AnalyticsView.qml` deleted.

## Not done

Android readers for `deal.booking` and the tax fields (issue #28). The plan page still opens full
width rather than inside the right-hand panel, because its tables need the room.
