import assert from "node:assert/strict";
import { load, plain } from "./load.mjs";
import { night, ext, ms } from "./fixtures.mjs";
const N = load("network.js");
const C = load("clashes.js");
const NS = "xyz.freequencies";
let w = 1;
const it = (kind, data, id, author = "0xa") => ({ ns: NS, kind, id: id || kind + ":" + w, author, hlc: { wall: w++ }, data });

test("board: posts are checked; kind and topic come from the lists; status defaults to Open", () => {
  assert.match(N.clean("post", { title: "Synth" }).error, /Fill in/);
  assert.deepEqual(plain(N.clean("post", { type: "Selling", topic: "Gear", title: " Juno-60 ", price: "900€", junk: 1 }).data),
    { type: "Selling", topic: "Gear", title: "Juno-60", price: "900€", status: "Open" });
  assert.match(N.clean("post", { type: "Begging", title: "x" }).error, /Fill in/);
  assert.equal(N.clean("post", { type: "Swap", title: "x", topic: "Nope" }).data.topic, undefined);
  assert.match(N.clean("answer", { text: "  " }).error, /Fill in/);
});
test("board: open first, newest first; done and expired go last; filters by kind and topic; replies in order", () => {
  const anchor = { ext: [
    it("post", { type: "Looking for", topic: "Band / project", title: "Drummer for a noise band" }, "p1"),
    it("post", { type: "Selling", topic: "Gear", title: "Juno-60", status: "Done" }, "p2"),
    it("post", { type: "Swap", topic: "Skills", title: "DJ set for decor", offer: "a 2h set", want: "decor" }, "p3"),
    it("post", { type: "Offering", topic: "Space", title: "Rehearsal room", until: "2026-01-01" }, "p4"),
    it("post", { type: "Offering", topic: "Space" }, "p5"),   // no title: ignored
    it("answer", { post: "p1", text: "me!" }, "a1", "0xb"), it("answer", { post: "p1", text: "when?" }, "a2"), it("answer", { post: "p3", text: "x" }, "a3")] };
  const b = N.boardOf(anchor, "", "", "2026-12-03");
  assert.deepEqual(plain(b.map((p) => p.id)), ["p3", "p1", "p4", "p2"]);
  assert.equal(b[2].done, true);
  assert.deepEqual(plain(N.boardOf(anchor, "Swap", "", "2026-12-03").map((p) => p.id)), ["p3"]);
  assert.deepEqual(plain(N.boardOf(anchor, "", "Gear", "2026-12-03").map((p) => p.id)), ["p2"]);
  assert.deepEqual(plain(N.answersOf(anchor, "p1").map((a) => a.d.text)), ["me!", "when?"]);
  assert.deepEqual(plain(N.search(b, "decor").map((p) => p.id)), ["p3"]);
});
test("availability: newest answer per person, yes and maybe, best option, my answer", () => {
  assert.match(N.clean("avail", { q: "Next residency", options: "" }).error, /Fill in/);
  const opts = Array.from({ length: 25 }, (_, i) => "Day " + i).join("\n");
  assert.equal(N.clean("avail", { q: "x", options: opts }).data.options.length, 21);
  const ev = { ext: [
    it("avail", { q: "Which weekend?", options: ["Fri 12", "Sat 13", "Sun 14"] }, "v1"),
    it("avail-ans", { avail: "v1", name: "Ana", yes: [0] }, "x1", "0xa"),
    it("avail-ans", { avail: "v1", name: "Ana", yes: [1], maybe: [2] }, "x2", "0xa"),   // newer: replaces
    it("avail-ans", { avail: "v1", name: "Rui", yes: [1, 1, 9], maybe: [1, 0] }, "x3", "0xb"),
    it("avail-ans", { avail: "other", name: "Zé", yes: [0] }, "x4", "0xc")] };
  const av = N.availsOf(ev)[0];
  const t = N.availTally(ev, av, "0xa", Date.now());
  assert.deepEqual(plain(t.rows.map((r) => [r.yes, r.maybe])), [[[], ["Rui"]], [["Ana", "Rui"], []], [[], ["Ana"]]]);
  assert.deepEqual(plain(t.best), [1]); assert.deepEqual(plain(t.people), ["Ana", "Rui"]);
  assert.deepEqual(plain(t.mine), { name: "Ana", yes: [1], maybe: [2] });
  assert.equal(N.availTally(ev, { ...av, d: { ...av.d, closes: "2020-01-01" } }, "0xa", Date.now()).closed, true);
  assert.deepEqual(plain(N.availCycle(null, 2)), { yes: [2], maybe: [] });
  assert.deepEqual(plain(N.availCycle({ yes: [2], maybe: [] }, 2)), { yes: [], maybe: [2] });
  assert.deepEqual(plain(N.availCycle({ yes: [], maybe: [2] }, 2)), { yes: [], maybe: [] });
});
test("busy: same artist or crew in the same week (not a clash), and 3+ nights in a month", () => {
  const occ = (n) => ({ ...n, seriesId: n.id, occ: n.startTime });
  const a = occ(night("a", { start: ms(2026, 11, 2, 22), end: ms(2026, 11, 3, 3), ext: [ext("artist", "a", { name: "Post Carbon" })] }));
  const b = occ(night("b", { start: ms(2026, 11, 5, 22), end: ms(2026, 11, 6, 3), ext: [ext("crew", "b", { name: "post carbon", role: "Door" })] }));
  const c = occ(night("c", { start: ms(2026, 11, 12, 22), end: ms(2026, 11, 13, 3), ext: [ext("artist", "c", { name: "Post Carbon" })] }));
  const d = occ(night("d", { status: "Cancelled", start: ms(2026, 11, 4, 22), end: ms(2026, 11, 5, 3), ext: [ext("artist", "d", { name: "Post Carbon" })] }));
  const m = C.busy([a, b, c, d]);
  const kinds = (o) => plain(m[C.occKey(o)].map((x) => x.kind + (x.other ? ":" + x.other.id : ":" + x.count)).sort());
  assert.deepEqual(kinds(a), ["month:3", "week:b"]);
  assert.deepEqual(kinds(c), ["month:3"]);
  assert.equal(m[C.occKey(d)], undefined);
  assert.match(C.busyLine(m[C.occKey(a)].find((x) => x.kind === "week"), "6 Dec"), /same week/);
  assert.match(C.busyLine({ kind: "month", name: "X", count: 3 }, ""), /3 nights this month/);
});
test("press: media contacts need a name and where they come from; sorted by name", () => {
  assert.match(N.clean("media", { name: "Rita" }).error, /Fill in/);
  const ok = N.clean("media", { name: "Rita", outlet: "Rádio Quântica", role: "Radio", beats: ["Experimental", "Nope"], source: N.MEDIA_SOURCES[1] });
  assert.deepEqual(plain(ok.data), { name: "Rita", outlet: "Rádio Quântica", role: "Radio", beats: ["Experimental"], source: N.MEDIA_SOURCES[1] });
  const anchor = { ext: [it("media", { name: "Zé", source: N.MEDIA_SOURCES[0] }, "m1"), it("media", { name: "Ana", source: N.MEDIA_SOURCES[0] }, "m2")] };
  assert.deepEqual(plain(N.list(anchor, "media").map((m) => m.d.name)), ["Ana", "Zé"]);
});
