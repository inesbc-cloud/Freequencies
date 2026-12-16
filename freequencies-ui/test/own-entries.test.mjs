import assert from "node:assert/strict";
import { load, plain } from "./load.mjs";
const Mine = load("mine.js");
const N = load("network.js");
const P = load("pool.js");
const OK = [N.POOL_CONSENT];
const H = 3600 * 1000, T = Date.UTC(2026, 11, 20, 22);

test("own entries: names fold for comparison; mine matches any of my addresses", () => {
  assert.equal(Mine.norm("  María   Paula! "), "maria paula");
  assert.equal(Mine.isMine("0xa", ["", "0xb", "0xa"]), true);
  assert.equal(Mine.isMine("", ["", "0xa"]), false);
  assert.equal(Mine.isMine("0xc", ["0xa"]), false);
});
test("own entries: the same event added twice is spotted (same name within a day and a half)", () => {
  const a = { id: "e1", title: "Freequencies", startTime: T, calendarId: "c" };
  const nights = [a, { id: "e2", title: "freequencies ", startTime: T + 2 * H }, { id: "e3", title: "Freequencies", startTime: T + 72 * H },
                  { id: "e4", title: "Other", startTime: T }, { id: "e1", seriesId: "e1", title: "Freequencies", startTime: T }];
  assert.deepEqual(plain(Mine.lookalikes(a, nights).map((x) => x.id)), ["e2"]);
  assert.deepEqual(plain(Mine.lookalikes({ id: "x", title: "" , startTime: T }, nights)), []);
});
test("own entries: duplicates in the artist pool are flagged by name", () => {
  const xs = [{ id: "p1", d: { name: "Maria Paula" } }, { id: "p2", d: { name: "maria  paula" } }, { id: "p3", d: { name: "Bo" } }];
  assert.deepEqual(plain(Mine.dupes(xs, (x) => x.d.name)), { p1: 2, p2: 2 });
});
test("identity tags: 'Black' is no longer offered; race and origin tags read as 'Marginalised communities'", () => {
  assert.equal(N.POOL_SELF.indexOf("Black"), -1);
  assert.ok(N.POOL_SELF.indexOf("Marginalised communities") >= 0);
  for (const x of ["Person of colour", "Racialised person", "Roma", "Migrant / diaspora"]) assert.equal(N.POOL_SELF.indexOf(x), -1);
  const d = N.clean("pool", { name: "A", contact: "a", consent: OK, self: ["Black", "Roma", "Woman"] }).data;
  assert.deepEqual(plain(d.self), ["Marginalised communities", "Woman"]);
  const anchor = { ext: [{ ns: "xyz.freequencies", kind: "pool", id: "p1", author: "0xa", hlc: { wall: 1 },
    data: { name: "A", contact: "a", consent: OK, self: ["Black"], updated: "2026-12-01" } }] };
  const all = P.entries(anchor, {}, "2026-12-15");
  assert.deepEqual(plain(all[0].d.self), ["Marginalised communities"]);
  assert.deepEqual(plain(P.entries(anchor, { self: "Marginalised communities" }, "2026-12-15").map((x) => x.id)), ["p1"]);
});
const NW = load("network.js");
test("ideas: one vote per person, my vote found, organiser status, most wanted first", () => {
  let w = 1;
  const it = (kind, data, id, author) => ({ ns: "xyz.freequencies", kind, id, author, hlc: { wall: w++ }, data });
  const anchor = { ext: [
    it("idea", { title: "Dark mode" }, "i1", "0xa"), it("idea", { title: "Ticket scanner" }, "i2", "0xb"), it("idea", { title: "Old" }, "i3", "0xb"),
    it("idea-vote", { idea: "i2" }, "v1", "0xa"), it("idea-vote", { idea: "i2" }, "v2", "0xc"), it("idea-vote", { idea: "i2" }, "v3", "0xc"),
    it("idea-vote", { idea: "i1" }, "v4", "0xb"),
    it("idea-status", { idea: "i3", status: "Done" }, "s1", "0xorg"), it("idea-status", { idea: "i1", status: "Planned" }, "s2", "0xnobody")] };
  const xs = NW.ideasOf(anchor, (a) => a === "0xa", (a) => a === "0xorg");
  assert.deepEqual(plain(xs.map((x) => [x.id, x.votes, x.status])), [["i2", 2, "Open"], ["i1", 1, "Open"], ["i3", 0, "Done"]]);
  assert.equal(xs[0].myVote, "v1"); assert.equal(xs[1].myVote, "");
  assert.equal(NW.clean("idea", { title: " " }).error !== undefined, true);
});
test("trocas: only offers, needs and swaps with no money", () => {
  let w = 1;
  const it = (data, id) => ({ ns: "xyz.freequencies", kind: "post", id, author: "0xa", hlc: { wall: w++ }, data });
  const anchor = { ext: [it({ type: "Offering", title: "Sound help" }, "p1"), it({ type: "Selling", title: "Synth", price: "200" }, "p2"),
    it({ type: "Looking for", title: "A drummer" }, "p3"), it({ type: "Offering", title: "Paid gig", price: "50" }, "p4"), it({ type: "Swap", title: "Decor for a set" }, "p5")] };
  assert.deepEqual(plain(NW.aidOf(anchor, "", "2026-12-16").map((p) => p.id).sort()), ["p1", "p3", "p5"]);
  assert.deepEqual(plain(NW.aidOf(anchor, "need", "2026-12-16").map((p) => p.id)), ["p3"]);
  assert.deepEqual(plain(NW.aidOf(anchor, "offer", "2026-12-16").map((p) => p.id).sort()), ["p1", "p5"]);
});
