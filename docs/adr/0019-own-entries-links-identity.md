# 0019. Your own entries, links that open, and identity tags

Status: proposed · 2026-12-15 · `freequencies_ui` 0.21.0 + `freequencies_core` 0.5.0

## Why

Testing 0.20.0 on Basecamp, the organiser added the same artist twice and the same event twice
and couldn't easily tidy up on her own: deleting an event was hidden inside *Edit details*, the
Network showed "edit" but no direct "remove", nothing pointed at the double, and an organiser had no
way to clear someone else's duplicate. The "Wider networks" links in the artist pool did nothing
when clicked: Basecamp's views can't reach the browser reliably (they have no network either).
And the identity tags named one group ("Black") next to "Person of colour", which she asked to
replace with a broader, self-chosen term.

## What

- **You own what you add.** Every entry carries its author's address (Scala). The view now checks
  "is this mine" against every address it knows for me on that calendar (`app.isMineOn`, lib
  `mine.js`), not only one, so my edit/remove links don't vanish when the calendar's signer and the
  device identity differ.
- **Remove where you see it.** Notice board posts and replies, venues, gear, crew, press and artist
  pool cards show *edit* and *remove* for my own entries (`OwnLinks.qml`), with a confirm
  (`ConfirmPopup.qml`). Editors of the Lisboa calendar see *remove (organiser)* on other people's
  entries, for duplicates and spam; only the author can change an entry (Scala's rule).
- **Only mine.** A chip next to the Network search shows just what I added, in every tab.
- **Doubles are pointed out.** Pool cards with the same folded name say "maybe added twice"; if I
  have more than one pool entry, the pool says so. An event with the same name within 36 hours of
  another says "Looks like the same event twice" with a link to the other.
- **Delete on the event.** The event panel has *Delete* next to *Duplicate* (same confirm as
  before; it now reports failure and closes the panel).
- **Links open.** `freequencies_core` 0.5.0 adds `openLink(url)`: http(s) only, printable ASCII,
  ≤ 2048 bytes, ≤ 20 a minute, passed as one argument to `/usr/bin/open` (macOS) or `xdg-open`,
  never through a shell. Every web link in the view goes through `Fq.openLink` → `app.openLink`:
  core first; with an older core, `Qt.openUrlExternally` and the link is copied too, so it's never
  lost. The three "Wider networks" addresses were checked live and point at the useful page.
- **Identity tags.** "Black" and "Person of colour" become one option, "Racialised person" (PT
  "Pessoa racializada", the term Portuguese anti-racist collectives use for themselves). "Roma" and
  "Migrant / diaspora" stay separate: they're different experiences. "In your own words" is named in
  the form as the place for anything else. Saved entries with the old options read as the new one
  (`POOL_SELF_OLD`). We didn't use "BIPOC" (a US term, little used in Portugal) or "marginalised
  communities" (describes what's done to people, not how they describe themselves).

## Not done

- No undo after a delete (Scala deletes for good). The confirm says so.
- Android doesn't show the new links yet (#28).
