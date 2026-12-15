# 0016. Joining a collective by invite only

Status: proposed · 2026-12-15

## Why

People should join a collective on Freequencies only when someone in it invites them. Until now
there were three ways in, and only one of them was an invite:

- the **share link** on every Freequencies calendar in the sidebar. It carries the calendar key,
  never expires, works for any number of people, and can't be withdrawn;
- **invite tickets** (Scala ADR 0022), buried in each calendar's ⚙ settings, one calendar at a
  time, as "editor" or "viewer", with no name, no expiry and no record of who sent it;
- "Join with a link" accepted either.

What Scala gives us (read in `scala_engine.hpp` / `scala_impl.cpp`):

- Whoever holds a calendar's key can **read** it and post `ext` items (comments, tasks, board posts).
  On an **Open** calendar they can also add events. On a **Closed** one only the owner and editors can.
- A **ticket** is a one-time key. `member.invite` offers a role, and the first valid `member.claim`
  gets it. Only owners and editors can offer or withdraw a ticket. The fold keeps the pending tickets
  (`invites`). The device that made a ticket keeps its link (`inviteLinks`).
- Removing a member (`member.set remove`) stops their writes from counting. The key can't be rotated,
  so they can still read what syncs.

How other apps handle it:

- **Discord** invites have an expiry and a maximum number of uses, and admins can see and revoke
  them.
- **Signal and WhatsApp** group links can require admin approval, and can be reset.
- **Discourse** lets only some members send invites. Each invite is addressed to a person and
  expires, and the forum records who invited whom.

The common lesson: personal invites that run out and can be withdrawn, a visible list of them, and
no permanent link that anyone can pass on.

## Decision

1. **One invite per person, one code.** An organiser opens **People · invite** and fills in:
   - who the invite is for (required);
   - the role: **Member** or **Organiser**;
   - when it runs out: 1, 7 (default) or 30 days;
   - which of the collective's calendars it covers. All the ones they manage are ticked by default,
     including the Funding library. The home calendar is always included.

   Freequencies makes one Scala ticket per calendar and packs the links into one code
   (`fqinv1.<base64url JSON>`, `fq/lib/invites.js`), with a ready-to-send message. The person pastes
   the message or the code into **Join with an invite**. They see who invited them, to what, as what,
   and until when. They give their name and join every calendar in one go.
2. **Roles in the collective's words.** Member = Scala `viewer`: sees everything, comments, takes
   tasks, answers polls, posts on boards, but doesn't add or change nights. Organiser = Scala
   `editor`: everything else, including inviting. Only organisers can invite, which is Scala's own
   rule.
3. **A shared record.** Each invite is an `ext` item `invite` on a **members anchor**: a hidden
   all-day event on 1 Jan 2000 with `fq_members = "anchor"` in the home calendar, the same pattern as
   the Network and Funding anchors. The record holds
   `{ for, role, by, exp, tickets: [{ cal, ticket }] }`, where `ticket` is the ticket **address**,
   which is already public in the log. Ticket keys never leave the inviting device except inside the
   code. Every organiser sees the list with its status: waiting · expires …, joined as …, used, or
   expired. Any organiser can withdraw an invite: this withdraws every pending ticket and deletes the
   record (organisers may delete anyone's item). The device that made an invite can copy it again.
4. **Expiry, enforced twice.** The joining app refuses an expired code. Every organiser's app also
   withdraws the pending tickets of expired invites: after each refresh, and every 10 minutes.
5. **Names, not addresses.** On arrival, the new person's app posts `joined { name, invite }` on the
   anchor once it has synced. **People** lists the home calendar's owner and roles by those names, or
   by the name the invite was for. Organisers can switch someone between Member and Organiser, or
   remove them from every collective calendar.
6. **One identity across the collective.** Joining with a code defaults "Appear as" to the main
   identity, so a person is the same address in each of the collective's calendars. They can still
   choose otherwise.
7. **Close the old doors.**
   - The sidebar's **share** link on Freequencies calendars is gone. Organisers invite from People.
     The ⚙ settings keep per-calendar invites for edge cases.
   - People warns about any collective calendar that is still Open ("anyone with an old link can add
     nights") and has a one-click **Members only** button that makes it Closed.
   - People who wrote something without having a role (they came in with an old link) are listed
     under **Here without an invite**, with **Let in as member**. This is the approval step Signal and
     WhatsApp offer.
8. Home shows **Join with an invite** on a fresh install with no Freequencies calendar.

## Not in this change

- **Taking a key back.** A removed person, or anyone who kept an old share link, can still read
  what syncs. This needs key rotation in Scala: a new key for the remaining members. That work
  belongs in vpavlin/scala.
- **Android.** The phone joins with the single `scala://` invite links for now. Reading `fqinv1.`
  codes and the People list come next in `mobile/`.
- **Lisboa.** The community calendar is shared between collectives and stays joined by its link.
- **Multi-use links with approval** (one link for a whole workshop, approve each person as they
  arrive) could be built on "Here without an invite" if collectives ask for it.

## Consequences

- The ext kinds `invite` and `joined` live on the members anchor, and the anchor is hidden from every
  view.
- An invite code carries the calendar keys and ticket keys. Like a Scala invite link, it's a bearer
  secret until it's used or runs out. The message says "Keep it to yourself".
- Tests: `freequencies-ui/test/invites.test.mjs` covers who can invite, code round-trip and damage,
  expiry, status, auto-withdraw, people and strangers.
