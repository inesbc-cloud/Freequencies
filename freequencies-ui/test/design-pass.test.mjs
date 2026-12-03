import assert from "node:assert/strict";
import { load } from "./load.mjs";
import { ext, night, ms } from "./fixtures.mjs";
const D = load("details.js");
const H = load("home.js");
const C = load("checklist.js");

test("dates: typed the Portuguese way or ISO, stored as yyyy-mm-dd", () => {
  const now = ms(2026, 12, 2);
  assert.equal(D.isoDate("17/12/2026"), "2026-12-17");
  assert.equal(D.isoDate("7.1.2027"), "2027-01-07");
  assert.equal(D.isoDate("07-01-27"), "2027-01-07");
  assert.equal(D.isoDate("17/12", now), "2026-12-17");
  assert.equal(D.isoDate("2026-1-5"), "2026-01-05");
  assert.equal(D.isoDate("next friday"), "next friday");
  assert.equal(D.showDate("2026-12-17"), "17/12/2026");
  assert.equal(D.showDate(""), "");
  const t = D.timesOf("28/11/2026", "23:00", "05:00");
  assert.equal(new Date(t.start).getDate(), 28);
  assert.match(D.timesOf("31/02/2026", "22:00", "").error, /date/);
});

test("home: overdue tasks on past events count, same as the header", () => {
  const now = ms(2026, 12, 2, 12);
  const past = night("old", { start: ms(2026, 11, 25, 22), ext: [ext("task", "old", { text: "Pay Damas", due: ms(2026, 11, 28) })] });
  const soon = night("soon", { start: ms(2026, 12, 10, 22), status: "Confirmed", ext: [ext("task", "soon", { text: "Print flyers", due: ms(2026, 12, 1) })] });
  const occs = [soon];                       // Home's occurrences are upcoming ones only
  const items = H.attention(occs, null, now, undefined, [past, soon]);
  const overdue = items.filter((x) => /^Overdue/.test(x.sub));
  assert.equal(overdue.length, C.overdueCount([past, soon], now));
  assert.ok(items.some((x) => x.text === "Pay Damas"));
  assert.equal(items.filter((x) => x.text === "Print flyers").length, 1);   // not twice
});
