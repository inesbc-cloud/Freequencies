import assert from "node:assert/strict";
import { load, plain } from "./load.mjs";
import { night, ext, ms, ME, OTHER } from "./fixtures.mjs";
const N = load("network.js");
const P = load("pool.js");
const M = load("map.js");
const A = load("alerts.js");
const NS = "xyz.freequencies";
let w = 1;
const it = (kind, data, id, author = "0xa") => ({ ns: NS, kind, id: id || kind + ":" + w, author, hlc: { wall: w++ }, data });
const OK = [N.POOL_CONSENT];

test("artist pool: consent and a contact are required; self-description only from the list", () => {
  assert.match(N.clean("pool", { name: "Ana B", contact: "@anab" }).error, /Fill in/);
  assert.match(N.clean("pool", { name: "Ana B", consent: OK }).error, /Fill in/);
  const d = N.clean("pool", { name: " Ana B ", contact: "@anab", consent: OK, does: ["DJ", "Juggler"], self: ["Woman", "made up"], gigs: "A few gigs" }).data;
  assert.deepEqual(plain(d.self), ["Woman"]);
  assert.deepEqual(plain(d.does), ["DJ"]);
  assert.equal(d.name, "Ana B");
  assert.equal(N.clean("pool", { name: "x", contact: "y", consent: OK }).data.self, undefined);   // nothing ticked: nothing stored
});
test("artist pool: filters, shortlist, no-consent entries hidden, fair daily order, stale last", () => {
  const anchor = { ext: [
    it("pool", { name: "Ana", contact: "a", consent: OK, does: ["DJ"], self: ["Woman"], gigs: "Just starting", updated: "2026-11-01" }, "p1"),
    it("pool", { name: "Bo", contact: "b", consent: OK, does: ["Live"], open: ["Being mentored"], updated: "2026-10-01" }, "p2"),
    it("pool", { name: "Cy", contact: "c", consent: OK, does: ["DJ"], self: ["Non-binary", "Trans"], updated: "2025-01-01" }, "p3"),
    it("pool", { name: "Dee", contact: "d" }, "p4")] };   // no consent: never shown
  const all = P.entries(anchor, {}, "2026-12-15");
  assert.deepEqual(plain(all.map((x) => x.id).sort()), ["p1", "p2", "p3"]);
  assert.equal(all[2].id, "p3"); assert.equal(all[2].stale, true);
  assert.deepEqual(plain(P.entries(anchor, { does: "DJ" }, "2026-12-15").map((x) => x.id).sort()), ["p1", "p3"]);
  assert.deepEqual(plain(P.entries(anchor, { self: "Trans" }, "2026-12-15").map((x) => x.id)), ["p3"]);
  assert.deepEqual(plain(P.entries(anchor, { open: "Being mentored" }, "2026-12-15").map((x) => x.id)), ["p2"]);
  assert.deepEqual(plain(P.entries(anchor, { gigs: "Just starting" }, "2026-12-15").map((x) => x.id)), ["p1"]);
  assert.deepEqual(plain(P.entries(anchor, { shortlist: { p2: true } }, "2026-12-15").map((x) => x.id)), ["p2"]);
  assert.deepEqual(plain(P.entries(anchor, { q: "ana" }, "2026-12-15").map((x) => x.id)), ["p1"]);
  // same order all day, and not alphabetical by construction
  assert.deepEqual(plain(P.entries(anchor, {}, "2026-12-15")), plain(all));
  const f = P.facets(all);
  assert.equal(f["does:DJ"], 2); assert.equal(f["self:Woman"], 1);
  assert.equal(P.stale({ updated: "2025-12-15" }, "2026-12-15"), false);
  assert.equal(P.stale({ updated: "2025-12-14" }, "2026-12-15"), true);
  assert.equal(P.mine(anchor, "0xa").id, "p1");
});
test("map: venues with coordinates are placed; nights grouped by venue; the rest listed", () => {
  const venues = [{ id: "v1", d: { name: "Damas", coords: "38.7183, -9.1285" } }, { id: "v2", d: { name: "Lux", coords: "38.7146, -9.1225" } },
                  { id: "v3", d: { name: "Galeria Zé dos Bois" } }];
  const occs = [{ id: "a", startTime: 3, fields: { venue: "damas" } }, { id: "b", startTime: 1, fields: { venue: "Damas" } },
                { id: "c", startTime: 2, fields: { venue: "Galeria Zé dos Bois" } }, { id: "d", startTime: 4, fields: { venue: "Somewhere" } }];
  const r = M.places(venues, occs, (o) => o.fields.venue);
  assert.deepEqual(plain(r.placed.map((p) => [p.name, p.nights.map((n) => n.id)])), [["Damas", ["b", "a"]], ["Lux", []]]);
  assert.deepEqual(plain(r.unplaced.map((p) => p.name)), ["Galeria Zé dos Bois"]);
  assert.deepEqual(plain(r.elsewhere.map((n) => n.id)), ["d"]);
  const v = M.frame(r.placed, 400, 300, 20);
  const a = M.xy(v, 38.7183, -9.1285), b = M.xy(v, 38.7146, -9.1225);
  for (const p of [a, b]) { assert.ok(p.x >= 0 && p.x <= 400 && p.y >= 0 && p.y <= 300) }
  assert.ok(a.x < b.x && a.y < b.y);    // west and north
  assert.ok(Math.abs(M.km({ lat: 38.7183, lon: -9.1285 }, { lat: 38.7146, lon: -9.1225 }) - 0.65) < 0.1);
  const lab = M.labelled(v, [{ id: "a", name: "A", lat: 38.7071, lon: -9.1446, nights: [] }, { id: "b", name: "B", lat: 38.7072, lon: -9.1440, nights: [1] }, ...r.placed]);
  assert.equal(lab.b, true); assert.equal(lab.a, undefined);    // the busier of two close pins gets the name
  const e = M.frame([], 400, 300);   // nothing placed: centred on Lisbon
  const c = M.xy(e, 38.7223, -9.1393); assert.ok(Math.abs(c.x - 200) < 1 && Math.abs(c.y - 150) < 1);
});
test("alerts: comments, new nights, tasks, board replies, borrows, poll answers; mine are skipped", () => {
  const now = ms(2026, 12, 15, 12);
  const n1 = { ...night("n1", { ext: [
      ext("comment", "n1", { text: "door at 23?" }, { ns: "scala", author: OTHER, id: "c1", wall: now - 1000 }),
      ext("comment", "n1", { text: "yes" }, { ns: "scala", author: ME, id: "c2", wall: now }),
      ext("task", "n1", { text: "Print wristbands", due: now + 3600000 }, { id: "t1" }),
      ext("task", "n1", { text: "Later", due: now + 3 * 86400000 }, { id: "t2" }),
      ext("poll", "n1", { q: "Which poster?", options: ["A", "B"] }, { id: "q1" }),
      ext("vote", "n1", { poll: "q1", choice: 0 }, { author: OTHER, id: "v1", wall: now - 50 })] }), creatorId: ME };
  const n2 = { ...night("n2", { title: "Ines's night", start: ms(2026, 12, 20, 22), end: ms(2026, 12, 21, 4) }), creatorId: OTHER };
  const old = { ...night("old", { title: "Past" }), creatorId: OTHER };   // already over: not "new"
  const n3 = { ...night("n3", { start: ms(2026, 12, 19, 22), end: ms(2026, 12, 20, 4), ext: [ext("comment", "n3", { text: "not for me" }, { ns: "scala", author: OTHER, id: "c3" })] }), creatorId: OTHER };
  const anchor = { ext: [
    it("post", { type: "Selling", title: "Juno-60" }, "p1", ME), it("answer", { post: "p1", text: "still there?" }, "a1", OTHER),
    it("answer", { post: "p1", text: "yes" }, "a2", ME),
    it("gear", { item: "CDJ-2000", owner: "us" }, "g1", ME), it("borrow", { gear: "g1", who: "Rádio X", from: "2026-12-20" }, "b1", OTHER),
    it("borrow", { gear: "gx", who: "us", from: "2026-12-21" }, "b2", ME), it("reply", { borrow: "b2", status: "ok" }, "r1", OTHER)] };
  const list = A.collect({ nights: [n1, n2, n3, old], meOf: () => ME, anchor, anchorMe: ME, now });
  assert.deepEqual(plain(list.map((x) => x.key).sort()),
    ["answer:a1", "borrow:b1", "comment:c1", "night:n2", "night:n3", "reply:r1", "task:t1:" + (now + 3600000), "vote:v1"].sort());
  const off = A.collect({ nights: [n1, n2, n3], meOf: () => ME, anchor, anchorMe: ME, now, kinds: { night: false, gear: false } });
  assert.ok(!off.some((x) => x.kind === "night" || x.kind === "gear"));
  // first run: all seen, nothing fresh; later a new one is fresh and unread
  let m = A.merge(list, {}, now, true);
  assert.equal(m.unread, 0); assert.equal(m.fresh.length, 0);
  const more = list.concat([{ key: "comment:c9", kind: "comment", at: now, title: "x" }]);
  m = A.merge(more, m.seen, now + 10, false);
  assert.deepEqual(plain(m.fresh.map((x) => x.key)), ["comment:c9"]);
  assert.equal(m.unread, 1); assert.equal(m.list[0].key, "comment:c9");
  m = A.merge(more, A.readAll(m.seen), now + 20, false);
  assert.equal(m.unread, 0); assert.equal(m.fresh.length, 0);
});
