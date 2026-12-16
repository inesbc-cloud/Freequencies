import assert from "node:assert/strict";
import { load, plain } from "./load.mjs";
const A = load("artist.js");
const at = (y, mo, d, h = 23) => new Date(y, mo - 1, d, h).getTime();

test("artist kit: EPK from the pool entry, text in PT and EN, what's missing", () => {
  const e = A.epkFromPool({ name: "", bio: "Techno from Lisbon.", bioPt: "Techno de Lisboa." }, { name: "Ságat", based: "Lisboa", links: "soundcloud.com/sagat", fee: "300–500" });
  assert.equal(e.name, "Ságat"); assert.equal(e.listen, "soundcloud.com/sagat");
  assert.deepEqual(plain(A.epkMissing(e)), ["contact"]);
  const pt = A.epkText({ ...e, contact: "sagat@mail.pt" }, "pt");
  assert.match(pt, /^Ságat\n\nTechno de Lisboa\./); assert.match(pt, /Cachet: 300–500/); assert.match(pt, /Marcações: sagat@mail\.pt/);
  assert.match(A.epkText(e, "en"), /Techno from Lisbon\./);
});
test("artist kit: my month — shows with fees, free days with the fee asked, totals", () => {
  const gigs = [{ id: "a", start: at(2027, 1, 9), title: "Noite", fee: "250", status: "confirmed" },
    { id: "b", start: at(2027, 1, 23), title: "Festa", fee: 150, status: "asked" },
    { id: "c", start: at(2027, 1, 30), title: "Off", fee: 999, status: "cancelled" },
    { id: "d", start: at(2027, 2, 1), title: "Feb", fee: 100, status: "confirmed" }];
  let marks = A.setMark({}, "2027-01-16", "free", "200€");
  marks = A.setMark(marks, "2027-01-17", "busy");
  marks = A.setMark(marks, "2027-01-02", "free");
  const m = A.month(2027, 0, gigs, marks, at(2027, 1, 5, 10));
  assert.equal(m.days.length, 31); assert.equal(m.lead, 4, "1 Jan 2027 is a Friday");
  assert.equal(m.confirmed, 250); assert.equal(m.asked, 150); assert.equal(m.shows, 2); assert.equal(m.free, 1, "past free days don't count");
  assert.equal(m.days[8].mark, "show"); assert.equal(m.days[15].fee, "200€"); assert.equal(m.days[16].mark, "busy");
  assert.deepEqual(plain(A.freeLines(m)), ["16/01 200€"]);
  assert.deepEqual(plain(A.setMark(marks, "2027-01-17", "")), plain({ "2027-01-16": { s: "free", fee: "200€" }, "2027-01-02": { s: "free" } }));
});
test("artist kit: recibos verdes — one per paid show that happened, withholding, late after a week", () => {
  const gigs = [{ id: "a", start: at(2027, 1, 9), title: "Noite", fee: 250, status: "confirmed" },
    { id: "b", start: at(2027, 1, 20), title: "Later", fee: 100, status: "confirmed" },
    { id: "c", start: at(2027, 1, 3), title: "Unpaid", fee: 0, status: "confirmed" },
    { id: "d", start: at(2027, 1, 4), title: "Asked", fee: 80, status: "asked" }];
  const r = A.receipts(gigs, {}, at(2027, 1, 18, 10), 23);
  assert.equal(r.length, 1); assert.equal(r[0].late, true); assert.equal(r[0].calc.withheld, 57.5); assert.equal(r[0].calc.net, 192.5);
  assert.equal(A.receipts(gigs, { a: true }, at(2027, 1, 18, 10))[0].done, true);
  assert.equal(A.receipts(gigs, {}, at(2027, 1, 12, 10))[0].late, false);
  assert.equal(A.todoCount(r), 1);
  assert.equal(A.rvCalc("300", 25).net, 225); assert.equal(A.rvCalc(100, "").wht, 23);
});
