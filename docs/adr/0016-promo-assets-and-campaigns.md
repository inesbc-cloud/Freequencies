# 0016. Promo: an asset creator and a campaign planner

Status: proposed · 2026-12-15 · `freequencies_ui` 0.18.0

## Why

Promo was one long panel: event, template, eight fields, photo, logo, five rows of look options,
download, and at the very bottom a "plan the campaign" button whose posts then lived in each
night's panel as a plain list. It mixed two jobs (make an image, plan when things go out) and did
neither as well as the tools promoters already use: Canva-style creators (template first, brand
kit kept, sizes, a caption next to the image) and Later/Buffer/Planoly-style planners (a calendar of
posts, phases, status, channels, what's due across everything). Those tools assume one brand and
paid social accounts; a DIY collective has several events at once, a few people sharing the work,
and channels beyond Instagram: listings (RA, Luma, the Lisboa calendar), Telegram/WhatsApp groups,
a newsletter, posters on the street.

## Decisions

- **Two tabs under Promo:** *Asset creator* and *Campaign planner* (second header row, like Events
  and Community).
- **Asset creator = four short steps** (event, template, words, look) that fold: words and look stay
  folded while the event fills them, with a one-line summary. Format and download sit under the
  picture. A **caption** to copy is written for every template, in the image's language.
- **Campaign planner**, per event: a run-up strip (one tick per post, today and show day marked),
  then the posts in phases (get it out there, build the hype, show week, show day, after), each with
  its time, T-label, channel, posted tick, and "make it →" that opens the asset creator on the right
  template (and artist). **This fortnight** lists what's due across every event, by day, late first.
- **Build the campaign** dates 14+ posts across Instagram, stories, listings, group chats, newsletter
  and posters (`Promo.campaign`). A late start squeezes the run-up into the days left instead of
  dating posts in the past. Series count from their next date.
- Posts stay ext kind `post` (#19) with an optional `tpl`; nothing is published from the app (no
  accounts, local-first): copy the caption, post it, tick it.
- The night panel shows one Promo line (n of m out, late, next) linking to the planner, instead of
  the full post list.

## Not done (next)

A month calendar of posts across events; per-post assignee; the image saved with the post.
