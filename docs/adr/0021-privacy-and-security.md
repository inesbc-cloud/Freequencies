# 0021. Privacy and security: what leaves the computer, and who sees what

Status: proposed · 2026-12-16

## Why

Ines asked whether Freequencies is peer-to-peer or a blockchain, and to protect everything as
much as possible, keeping things local where we can. An audit of `freequencies-ui`,
`freequencies_core` and the ADRs found that the shared data is well protected by Scala/Loam, and a
few things reached other websites without anyone choosing it.

## What Freequencies is

- **Peer-to-peer and local-first, not a blockchain.** No Freequencies server, no ledger, no tokens.
  Each shared calendar is an append-only log kept on every member's device, signed by its author and
  sealed with that calendar's key (Scala on Loam). It travels over Logos Messaging (Waku) relays and,
  near by, Bluetooth (`ble_mesh`). Relays carry sealed messages they can't read.
- **Files** (posters, riders, contracts) are in Logos Storage, sealed with the calendar key.
- **Who can read**: whoever holds a calendar's key. **Who can write what**: Scala's roles (owner,
  editor = Organiser, viewer = Member) and its ext rule (only an item's author or an editor changes it).

## Found

| What | Before | Now |
|---|---|---|
| Poster given as a web link | every member's app loaded it from that website at once: a tracking pixel tells its owner each member's IP and when they looked | not loaded until you click **show the poster (loads it from …)**, unless you switch web pictures on |
| Weather | venue coordinates sent to Open-Meteo at 4 decimals (~10 m), a door that may not be public | rounded to 2 decimals (~1 km); can be switched off |
| Luma listings | fetched every hour from lu.ma | still the default; can be switched off (then only **update now**) |
| Desktop notifications | event names and comment text on the macOS / Linux notification, readable on a locked screen | by default only "Something new" / "An event starts soon"; details can be switched on |
| Pool intro | "Only Lisboa members see it" | says it's everyone in Lisboa, including people who join later, and that leaving can't wipe copies already synced |

Checked and fine: `freequencies_core` builds the weather URL from two validated numbers and the
feed URL from a fixed list; notifications and links run programs with arguments, never a shell;
links are http(s) only and rate-limited; the map draws offline with no tiles; the shortlist,
alerts and caches stay in local Settings; public copies never include pool, Press or Network data.

## Decision

1. A **PRIVACY** link in the header opens `PrivacyPopup.qml`: four switches (kept in Settings
   `freequencies-privacy`, this computer only) and a plain "who sees what". Logic in
   `fq/lib/privacy.js`, tested in `test/privacy.test.mjs`.
2. Defaults lean private: web pictures off, notification details off; weather and Luma on, because a
   collective expects them and they carry no event data.

## Needs Scala / Logos (upstream)

- **Key rotation on removal**: a removed member, or anyone holding an old share link, can still read
  what syncs next (ADR 0017). Needs a new calendar key for the remaining members in vpavlin/scala.
- **Per-group visibility inside a calendar**: Network, Artist pool and Press live in Lisboa, joined by
  a link shared between collectives. Self-description tags (special-category data under the GDPR) and
  press contacts can't be limited to fewer people until Scala supports sealed sub-spaces or per-item
  recipients.
- **Forgetting**: a deleted item is a tombstone; earlier copies stay in members' logs. True erasure
  needs log compaction in Loam.
- **Local storage at rest**: the logs are as safe as the computer. Encrypting the local store (or
  relying on FileVault / disk encryption) is Basecamp's and the OS's job.
- **Metadata**: relays can see that a device is talking, when and how much (not what). Better
  metadata privacy is Logos Messaging's roadmap.
