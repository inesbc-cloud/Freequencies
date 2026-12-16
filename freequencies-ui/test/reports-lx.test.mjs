import assert from "node:assert/strict";
import { load, plain } from "./load.mjs";
const R = load("reports.js");
const NS = "xyz.freequencies";
let w = 1;
const x = (kind, data, id) => ({ ns: NS, kind, id: id || kind + ":" + w, author: "0xa", hlc: { wall: w++ }, data });
const T = (m, d) => Date.UTC(2026, m, d, 12);
const ev = (id, m, d, fields, ext) => ({ id, calendarId: "c", title: "Night " + id, startTime: T(m, d), endTime: T(m, d) + 3600000, fields, ext });
const FROM = Date.UTC(2026, 0, 1), TO = Date.UTC(2027, 0, 1);
const evs = [
  ev("a", 2, 6, { status: "Confirmed", venue: "Damas", type: "Club night" }, [
    x("tickets", { sold: 100, capacity: 200, price: 8 }), x("budget", { label: "Apoio DGArtes", amount: 1000, dir: "in" }),
    x("budget", { label: "Bar", amount: 300, dir: "in" }), x("budget", { label: "Aluguer sala", amount: 400, dir: "out" }),
    x("budget", { label: "Som e luzes", amount: 250, dir: "out" }), x("budget", { label: "Cartazes", amount: 50, dir: "out" }),
    x("artist", { name: "Maria Paula", fee: 300, status: "confirmed", local: true, wnb: true }, "b1"),
    x("artist", { name: "Bo", fee: 0, status: "confirmed", first: true }, "b2")]),
  ev("b", 5, 20, { status: "Confirmed", venue: "damas" }, [x("tickets", { sold: 150, capacity: 200, price: 0 }),
    x("artist", { name: "maria  paula", fee: 300, status: "confirmed" }, "b3"), x("artist", { name: "Cy", status: "cancelled" }, "b4")]),
  ev("c", 6, 1, { status: "Cancelled", venue: "ZDB" }, [x("budget", { label: "x", amount: 999, dir: "out" })]),
  ev("d", 8, 9, { status: "Hold", venue: "Musicbox" }, [x("artist", { name: "Maria Paula", fee: 300, status: "asked" }, "b5")]),
];
const pool = [{ d: { name: "Maria Paula", self: ["Woman", "Marginalised communities"] } }, { d: { name: "Bo", self: ["Woman"] } }];

test("lx reports: money by source and category, fill, break-even, months", () => {
  const o = R.overview(evs, FROM, TO, (v) => (v === "Musicbox" ? 450 : 0));
  assert.equal(o.events, 3);
  assert.equal(o.audience, 250);
  assert.equal(o.inBy["Grants and support"], 1000); assert.equal(o.inBy["Bar"], 300); assert.equal(o.inBy["Tickets"], 800);
  assert.equal(o.outBy["Venue"], 400); assert.equal(o.outBy["Sound, lights and gear"], 250); assert.equal(o.outBy["Promo and design"], 50);
  assert.equal(o.outBy["Artist fees"], 900);
  assert.equal(o.incomeRows[0].k, "Grants and support");
  assert.equal(Math.round(o.fill * 100), 63);              // (0.5 + 0.75) / 2
  assert.equal(o.months[2].events, 1); assert.equal(o.months[6].events, 0);   // the cancelled one doesn't count
  assert.equal(o.avgTicket, 8);   // paid tickets only
});
test("lx reports: artists, fees, pool groups only counted and small counts hidden", () => {
  const a = R.artists(evs, FROM, TO, pool);
  assert.equal(a.artists, 2); assert.equal(a.bookings, 4); assert.equal(a.paid, 3); assert.equal(a.unpaid, 1);
  assert.equal(a.avgFee, 300); assert.equal(a.inPool, 2);
  assert.equal(a.groups["Woman"], 2);
  assert.deepEqual(plain(a.groupRows.map((g) => [g.k, g.shown])), [["Woman", false], ["Marginalised communities", false]]);
  assert.equal(R.safeCount(2), "fewer than 3"); assert.equal(R.safeCount(5), "5"); assert.equal(R.safeCount(0), "0");
  assert.equal(a.repeat, 1); assert.equal(a.top[0].n, 3);
});
test("lx reports: venues grouped by name, CSV for funders", () => {
  const v = R.venueRows(evs, FROM, TO, () => 0);
  assert.equal(v[0].name, "Damas"); assert.equal(v[0].events, 2); assert.equal(v[0].avgAudience, 125);
  const csv = R.activityCsv(evs, FROM, TO).split("\n");
  assert.equal(csv.length, 4);
  assert.match(csv[0], /^Date,Event,Venue/);
  assert.equal(csv[1], "2026-03-06,Night a,Damas,Club night,100,200,no,no,2,300,2100,1000,1100,EUR");
  assert.match(csv[2], /,yes,/);
  assert.equal(R.csvCell('a "b", c'), '"a ""b"", c"');
});
const F = load("funding.js");
test("funding suggestions: each one passes the link form; ones already added drop out", () => {
  for (const s of F.SUGGESTED) assert.equal(F.linkData(s).error, undefined, s.name);
  assert.equal(F.suggestionsFor(null).length, F.SUGGESTED.length);
  const anchor = { ext: [{ ns: "xyz.freequencies", kind: "fund-link", id: "l1", author: "0xa", hlc: { wall: 1 }, data: { name: "x", url: F.SUGGESTED[1].url + "/" } }] };
  assert.deepEqual(plain(F.suggestionsFor(anchor).map((s) => s.name)), plain(F.SUGGESTED.filter((_, i) => i !== 1).map((s) => s.name)));
});
