# 0022. Promo photos kept locally, emerging and veteran artists, ideas for the app, Trocas

Status: proposed · 2026-12-16 · `freequencies_ui` 0.22.0, `freequencies_core` 0.6.0

## Why

- A photo picked in the Asset creator didn't show in the preview or the download. Phone photos
  are often HEIC or very large, which Qt in Basecamp can't (or won't) draw, and the picked path
  could also disappear between sessions.
- Collectives want to notice, and report, who is starting out and who has been around a long time.
- The app is crowd-made: the people using it should decide what comes next.
- The scene runs on favours. The Notice board already had "Offering", "Looking for" and "Swap"
  posts, but they were mixed in with selling and buying.

## What

- **Photos.** `freequencies_core` 0.6.0 `importImage(path)` copies the picked photo into the app's
  own folder on this computer (`~/Library/Application Support/Freequencies/photos`, or
  `~/.local/share/freequencies/photos`), converting it to a JPEG no wider than 2400 px on macOS
  (`sips`, no shell). Nothing is uploaded. The canvas loads it with a bounded `sourceSize` and says
  so when a picture can't be drawn. With an older core the picked file is used as before.
- **Emerging / Veteran.** The artist pool asks "Playing since (year, optional)". 2 years or less
  is Emerging, 10 years or more is Veteran, worked out each year; a filter on the pool. Each
  booking has two exclusive ticks, prefilled from the pool, counted in Reports (Artists and
  For funders) and in the application text.
- **"Marginalised communities"** tag is now small, faint text under the card, and the pool intro
  says who it covers (migrants, BIPOC and racialised people, LGBTQIA+, low incomes, disabled
  people, women) without anyone having to say which.
- **Ideas for the app** (Network tab). `idea {title, text}` by anyone, `idea-vote {idea}`: one
  per person (unique authors are counted; my vote is my own item, so I can take it back),
  `idea-status {idea, status}`: Planned / Done, counted only from organisers of the Lisboa
  calendar. Planned first, then by votes. Authors edit and remove their own ideas.
- **Trocas** (Network tab "Mutual aid", PT "Trocas"): *Offers & needs* shows the board's
  Offering / Looking for / Swap posts that carry no price — same items, no second place to
  write — and *Gear to lend* is the gear library with borrow dates (the old Gear tab moved here).
  "+ Offer" and "+ Ask for help" open a board post preset. No ratings, no counts per person.
- **Links.** Every web link also copies itself when opened, and lists of links have "copy link".

## Limits

- Votes and statuses are plain Scala items: anyone can post a vote item, so the count is of
  distinct identities, not people. Fine for a collective that joins by invite (ADR 0017).
- On Linux the core only copies JPEG and PNG; other formats show the error and ask for a JPEG.
- Android doesn't read `idea*` items or the stage yet (#28).
