import assert from "node:assert/strict";
import { load, plain } from "./load.mjs";
const P = load("promo.js");
const at = (y, mo, d, h = 23, mi = 0) => new Date(y, mo - 1, d, h, mi).getTime();

test("promo: date line and countdown words in EN and PT", () => {
  const s = at(2026, 11, 28, 23), e = at(2026, 11, 29, 5);
  assert.equal(P.whenLine(s, e, "en"), "SAT 28 NOV · 23:00–05:00");
  assert.equal(P.whenLine(s, e, "pt"), "SÁB 28 NOV · 23:00–05:00");
  assert.equal(P.countdown(s, at(2026, 11, 28, 10), "en"), "TONIGHT");
  assert.equal(P.countdown(s, at(2026, 11, 27, 10), "pt"), "AMANHÃ");
  assert.equal(P.countdown(s, at(2026, 11, 24, 10), "en"), "THIS SATURDAY");
  assert.equal(P.countdown(s, at(2026, 11, 10, 10), "en"), "IN 18 DAYS");
  assert.equal(P.countdown(s, at(2026, 11, 30, 10), "en"), "");
});
test("promo: every template fills from the night", () => {
  const f = { title: "Noite", venue: "Desterro", start: at(2026, 11, 28, 23), end: at(2026, 11, 29, 5), lang: "en", now: at(2026, 11, 28, 9),
    lineup: [{ name: "Late One", set: "02:00" }, { name: "Opener", set: "23:00" }], artist: "Opener", ticket: "last", price: "8 EUR" };
  for (const t of P.TEMPLATE_ORDER) { const r = P.fill(t, f); assert.ok(r.big, t); }
  assert.equal(P.fill("artist", f).big, "OPENER");
  assert.equal(P.fill("artist", f).kicker, "NOITE");
  assert.deepEqual(plain(P.fill("timetable", f).rows), [["23:00", "OPENER"], ["02:00", "LATE ONE"]]);
  assert.equal(P.fill("countdown", f).big, "TONIGHT");
  assert.equal(P.fill("tickets", f).big, "LAST TICKETS");
  assert.deepEqual(plain(P.fill("lineup", f).lines), ["LATE ONE", "OPENER"]);
  assert.equal(P.fill("announce", {}).big, "NAME OF THE EVENT");
});
test("promo: file names and big text size", () => {
  assert.equal(P.fileName("artist", "Freequencies 02", "Ságat Á", "feed"), "freequencies-02-artist-sagat-a-feed.png");
  assert.equal(P.fileName("lineup", "", "", "story"), "night-lineup-story.png");
  assert.ok(P.bigSize("A", 1000) <= 260 && P.bigSize("A VERY LONG ARTIST NAME INDEED", 1000) >= 72);
});
test("promo: the campaign dates every stage and skips what's planned", () => {
  const night = { title: "Noite", startTime: at(2026, 11, 28, 23) };
  const c = P.campaign(night, ["A", "B", "C"], [{ d: { text: "Announce: Noite" } }]);
  const texts = c.map((p) => p.text);
  assert.ok(!texts.includes("Announce: Noite"));
  assert.ok(texts.includes("Artist card: C"));
  const a = c.find((p) => p.text === "Artist card: A"), cc = c.find((p) => p.text === "Artist card: C");
  assert.ok(a.when < cc.when);
  assert.equal(new Date(c.find((p) => p.text.startsWith("Thank")).when).getDate(), 29);
  assert.deepEqual(plain(P.campaign({}, [], [])), []);
});
test("campaign: every channel a DIY night uses, each post with its asset", () => {
  const night = { title: "Noite", startTime: at(2026, 11, 28, 23) };
  const c = P.campaign(night, ["A"], []);
  const ch = new Set(c.map((p) => p.channel));
  for (const k of ["Instagram", "IG story", "Listings", "Telegram", "Newsletter", "Posters"]) assert.ok(ch.has(k), k);
  assert.equal(c.find((p) => p.text === "Artist card: A").tpl, "artist");
  assert.equal(c.find((p) => p.text.startsWith("Newsletter")).tpl, "");
});
test("campaign: template of a post, phases, T-labels, stats", () => {
  assert.equal(P.tplOf({ text: "Line-up reveal: X" }), "lineup");
  assert.equal(P.tplOf({ text: "Artist card: Ana" }), "artist");
  assert.equal(P.tplOf({ text: "Book the van" }), "");
  assert.equal(P.tplOf({ text: "Line-up reveal", tpl: "" }), "");      // a stored tpl wins
  assert.equal(P.artistOf({ text: "Artist card: Ana B" }), "Ana B");
  const s = at(2026, 11, 28, 23);
  assert.equal(P.phaseOf(at(2026, 11, 1, 18), s), "early");
  assert.equal(P.phaseOf(at(2026, 11, 18, 18), s), "build");
  assert.equal(P.phaseOf(at(2026, 11, 27, 18), s), "week");
  assert.equal(P.phaseOf(at(2026, 11, 28, 12), s), "day");
  assert.equal(P.phaseOf(at(2026, 11, 29, 12), s), "after");
  assert.equal(P.phaseOf(undefined, s), "undated");
  assert.equal(P.tLabel(at(2026, 11, 14, 18), s), "T-14");
  assert.equal(P.tLabel(at(2026, 11, 28, 9), s), "show day");
  const posts = [{ d: { when: at(2026, 11, 1), done: true } }, { d: { when: at(2026, 11, 20) } }, { d: { when: at(2026, 11, 27) } }, { d: {} }];
  const st = P.stats(posts, at(2026, 11, 22));
  assert.equal(st.total, 4); assert.equal(st.done, 1); assert.equal(st.late, 1);
  assert.equal(st.next, posts[2]);
  assert.deepEqual(plain(P.byPhase(posts, s).map((g) => g.k)), ["early", "build", "week", "undated"]);
  assert.equal(P.stateOf(posts[1], at(2026, 11, 22)), "late");
});
test("caption: words to paste with the image, EN and PT", () => {
  const f = { title: "Noite", venue: "Desterro", start: at(2026, 11, 28, 23), end: at(2026, 11, 29, 5), lineup: [{ name: "Ana", set: "23:00" }, { name: "Rui", set: "" }], lang: "en" };
  const a = P.caption("announce", f);
  assert.match(a, /^Save the date\./); assert.match(a, /Noite/); assert.match(a, /Sat 28 Nov · 23:00–05:00 · Desterro/);
  assert.match(a, /With Ana, Rui/); assert.match(a, /Link in bio\.$/);
  assert.match(P.caption("artist", { ...f, artist: "Ana", lang: "pt" }), /^No cartaz: Ana\./);
  assert.match(P.caption("timetable", f), /23:00  Ana/);
  assert.doesNotMatch(P.caption("thanks", f), /Link in bio/);
  assert.match(P.caption("tickets", { ...f, ticket: "soldout" }), /^Sold out/);
});
test("campaign: a late start squeezes the run-up into the days left", () => {
  const night = { title: "Noite", startTime: at(2026, 11, 28, 23) };
  const now = at(2026, 11, 25, 10);
  const c = P.campaign(night, ["A"], [], now);
  for (const p of c) assert.ok(p.when >= at(2026, 11, 25, 0), p.text);
  const ann = c.find((p) => p.text.startsWith("Announce")), tk = c.find((p) => p.text.startsWith("Tickets"));
  assert.ok(ann.when <= tk.when);
});

// ── artist side (ADR 0023) ──
test("promo artist: templates fill from your name, dates and release", () => {
  const dates = [{ start: at(2027, 2, 5, 23), city: "Porto", venue: "Maus Hábitos" }, { start: at(2027, 1, 28, 23), city: "Lisboa", venue: "Desterro" }];
  const f = { me: "Ságat", title: "Raiz", venue: "Desterro", city: "Lisboa", start: at(2027, 1, 28, 23), dates, kind: "ep", lang: "en", extra: "Bandcamp · Spotify" };
  for (const t of P.ARTIST_ORDER) { const r = P.fill(t, f); assert.ok(r.big, t); assert.ok(P.caption(t, f).length > 5, t); assert.equal(P.sideOf(t), "artist"); }
  assert.deepEqual(plain(P.fill("tour", f).rows), [["28 JAN", "LISBOA · DESTERRO"], ["5 FEB", "PORTO · MAUS HÁBITOS"]]);
  assert.equal(P.fill("tour", f).kicker, "SÁGAT");
  assert.equal(P.fill("release", f).kicker, "SÁGAT · NEW EP");
  assert.deepEqual(plain(P.fill("release", f).lines), ["OUT 28 JAN"]);
  assert.deepEqual(plain(P.fill("release", { ...f, lang: "pt" }).lines), ["SAI A 28 JAN"]);
  assert.deepEqual(plain(P.fill("outnow", { ...f, lang: "pt" }).lines), ["JÁ SAIU"]);
  assert.equal(P.fill("gig", f).kicker, "SÁGAT · PLAYING");
  assert.equal(P.fill("tour", {}).kicker, "ARTIST NAME");
  assert.match(P.caption("release", { ...f, lang: "pt" }), /^Novo EP: Raiz\./);
  assert.match(P.caption("tour", f), /28 Jan  Lisboa, Desterro/);
  assert.equal(P.sideOf("announce"), "promoter");
  assert.deepEqual(plain(P.orderOf("promoter")), plain(P.TEMPLATE_ORDER));
  assert.equal(P.fileName("release", "", "Ságat", "feed"), "sagat-release-feed.png");
});
test("promo artist: release, show and tour run-ups", () => {
  const rel = P.artistCampaign("release", { title: "Raiz", startTime: at(2027, 3, 1, 0) }, [], [], at(2027, 1, 1, 9));
  assert.equal(rel[0].text, "Announce the release: Raiz"); assert.equal(rel[0].tpl, "release");
  const out = rel.find(p => p.tpl === "outnow"); assert.equal(new Date(out.when).getDate(), 1);
  assert.ok(rel.some(p => p.when > at(2027, 3, 1, 0)), "after-release posts");
  const gig = P.artistCampaign("gig", { title: "Noite", startTime: at(2027, 3, 1, 23) }, [], [{ d: { text: "Tonight: Noite" } }], at(2027, 1, 1, 9));
  assert.ok(!gig.some(p => p.text === "Tonight: Noite"), "skips what's planned");
  const d1 = at(2027, 3, 1, 23), d2 = at(2027, 3, 8, 23);
  const tour = P.artistCampaign("tour", { title: "Tour", startTime: d1 }, [{ start: d2, city: "Porto" }, { start: d1, city: "Lisboa" }], [], at(2027, 1, 1, 9));
  const tn = tour.find(p => p.text === "Tonight: Porto"); assert.equal(new Date(tn.when).getDate(), 8);
  const wk = tour.find(p => p.text === "This week: Porto"); assert.equal(new Date(wk.when).getDate(), 5);
  const ty = tour.find(p => p.tpl === "athanks"); assert.equal(new Date(ty.when).getDate(), 9);
  assert.equal(P.artistCampaign("gig", {}, [], [], 0).length, 0);
});
test("promo artist: dates typed by hand", () => {
  const r = P.parseDates("28/01 Lisboa, Desterro\nnot a date\n5.2.2027 - Porto\n03/12 Braga", at(2026, 12, 16, 10));
  assert.equal(r.length, 3);
  assert.equal(new Date(r[0].start).getFullYear(), 2027); assert.equal(r[0].city, "Lisboa"); assert.equal(r[0].venue, "Desterro");
  assert.equal(r[1].city, "Porto"); assert.equal(new Date(r[1].start).getMonth(), 1);
  assert.equal(new Date(r[2].start).getFullYear(), 2027, "a past day goes to next year");
});
