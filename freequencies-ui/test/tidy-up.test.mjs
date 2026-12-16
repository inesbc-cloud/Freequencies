// ADR 0018: the plan opens from the event, deals per booking with tax, Network in six tabs.
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { load, plain } from "./load.mjs";
const D = load("deal.js");
const P = load("production.js");
const here = path.dirname(fileURLToPath(import.meta.url));
const qml = (f) => fs.readFileSync(path.join(here, "../qml", f), "utf8");
const NS = "xyz.freequencies";
let w = 1;
const it = (kind, data, id) => ({ ns: NS, kind, id: id || kind + ":" + w, author: "0xa", hlc: { wall: w++ }, data });

test("deal: tax on both sides (IVA, IRS withholding, agent, own costs)", () => {
  const d = D.parse({ type: "flat", fee: 500, iva: 23, wht: 23, agent: 10, acosts: 40 }).data;
  const t = plain(D.taxes(d, 500));
  assert.deepEqual(t, { fee: 500, iva: 115, invoice: 615, wht: 115, paid: 500, cost: 615, agent: 50, own: 40, keeps: 295 });
  // the promoter gets the IVA back: it is no longer a cost
  const back = D.parse({ type: "flat", fee: 500, iva: 23, ivaBack: true, wht: 23 }).data;
  assert.equal(D.taxes(back, 500).cost, 500);
  // exempt artist, no withholding: the fee is what lands
  const ex = D.parse({ type: "flat", fee: 300, iva: 0, wht: 0 }).data;
  assert.equal(D.taxes(ex, 300).paid, 300);
  assert.equal(D.taxes(ex, 300).keeps, 300);
  // IVA you can't get back lowers your result and shows as its own budget line
  const base = { price: 10, capacity: 200, costs: [{ label: "Venue", amount: 500 }] };
  const withIva = D.parse({ ...base, type: "flat", fee: 400, iva: 23 }).data;
  assert.equal(D.at(withIva, 1).promoter, 2000 - 500 - 400 - 92);
  assert.deepEqual(plain(D.budgetLines(withIva, 1, "").map((l) => l.label)), ["Flat fee", "IVA on the fee", "Venue"]);
  assert.match(D.parse({ type: "flat", fee: 1, wht: 120 }).error, /percentages/);
});

test("deal: one per booking; an old event-wide deal or the booking's fee is the starting point", () => {
  const ev = { ext: [it("deal", { type: "door", pct: 60 }), it("deal", { booking: "artist:b", type: "flat", fee: 250 }), it("deal", { booking: "artist:b", type: "flat", fee: 300 })] };
  assert.equal(D.dealFor(ev, { id: "artist:b" }).fee, 300);
  assert.equal(D.dealFor(ev, { id: "artist:c" }).type, "door");
  assert.deepEqual(plain(D.dealFor({ ext: [] }, { id: "artist:c", fee: 180 })), { type: "flat", fee: 180 });
  assert.equal(D.parse({ type: "flat", fee: 1, booking: "artist:b" }).data.booking, "artist:b");
});

test("plan: the event's own sections aren't shown twice; next milestone", () => {
  const s = P.seedPlan("club");
  const mods = P.planModules(s.plan);
  for (const m of ["lineup", "crew", "budget", "tickets", "comms", "gear", "files"]) assert.ok(!mods.includes(m), m);
  assert.ok(mods.includes("timeline") && mods.includes("ros"));
  assert.ok(!P.missingPlanModules(s.plan).some((m) => P.MODULES[m].section));
  const night = { startTime: 100 * 86400000, ext: [it("prod-row", { row: "m1", table: "milestones", order: 10, cells: { t: 14, task: "Reveal", done: false } }),
                                                 it("prod-row", { row: "m2", table: "milestones", order: 20, cells: { t: 21, task: "Book", done: true } })] };
  assert.equal(P.nextMilestone(night).task, "Reveal");
});

test("screens: no Production tab, no Day/Timeline buttons, seven Network tabs (ADR 0022 adds Ideas, Gear folds into Trocas), picker waits for typing", () => {
  const v = qml("FreequenciesView.qml");
  assert.ok(!/k: "production", l: Fq.t\("Production"\)/.test(v));
  assert.ok(!/\{ m: "day", t: "Day" \}/.test(v) && !/\{ m: "timeline", t: "Timeline" \}/.test(v));
  assert.ok(/PlanSection/.test(qml("fq/NightPanel.qml")));
  const n = qml("fq/views/NetworkView.qml");
  const tabs = /model: \[(\{ k: "board"[^\]]*)\]/.exec(n)[1].match(/k: "/g).length;
  assert.equal(tabs, 7);
  assert.ok(/if \(!q\) return out/.test(qml("fq/popups/ArtistPopup.qml")));
  assert.ok(!/Deal calculator/.test(qml("fq/views/ReportsView.qml")));
  assert.ok(!fs.existsSync(path.join(here, "../qml/fq/views/AnalyticsView.qml")));
});
