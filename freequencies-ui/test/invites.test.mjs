import assert from "node:assert/strict";
import { load, plain } from "./load.mjs";
const I = load("invites.js");
const NS = "xyz.freequencies";
let w = 1;
const it = (kind, data, id, author = "0xowner") => ({ ns: NS, kind, id, author, hlc: { wall: w++ }, data });
const link = (cal, t) => `scala://join?id=${cal}&key=k${cal}&name=Crew&inv=${t.repeat(64).slice(0, 64)}`;

test("invites: only owners and editors can invite", () => {
  const cal = { id: "c1", owner: "0xo", roles: { "0xe": "editor", "0xa": "admin", "0xv": "viewer" } };
  assert.equal(I.canManage(cal, "0xo"), true);
  assert.equal(I.canManage(cal, "0xe"), true);
  assert.equal(I.canManage(cal, "0xa"), true);
  assert.equal(I.canManage(cal, "0xv"), false);
  assert.equal(I.canManage(cal, "0xstranger"), false);
  assert.equal(I.canManage(cal, ""), false);
  const cals = [cal, { id: "c2", owner: "0xz", roles: {} }];
  assert.deepEqual(plain(I.invitable(cals, () => "0xe").map((c) => c.id)), ["c1"]);
});

test("invites: the code round-trips, keeps accents, and is found inside a pasted message", () => {
  const inv = { collective: "Freequências", forName: "  Joana  Ribeiro ", by: "Inês", role: "organiser", exp: 1800000000000, record: "invite:a:1",
                links: [{ cal: "c1", name: "Crew", link: link("c1", "a") }, { cal: "c2", name: "Funding", link: link("c2", "b") },
                        { cal: "c3", name: "bad", link: "https://evil.example" }] };
  const code = I.encode(inv);
  assert.match(code, /^fqinv1\.[A-Za-z0-9_-]+$/);
  const msg = I.message(Object.assign({}, inv, { code }), "Fri 25 Dec");
  assert.match(msg, /Hi Joana Ribeiro/);
  assert.match(msg, /as organiser/);
  const d = I.decode("hey!\n" + msg + "\nsee you");
  assert.equal(d.ok, true);
  assert.equal(d.invite.collective, "Freequências");
  assert.equal(d.invite.forName, "Joana Ribeiro");
  assert.equal(d.invite.by, "Inês");
  assert.equal(d.invite.role, "organiser");
  assert.equal(d.invite.exp, 1800000000000);
  assert.equal(d.invite.record, "invite:a:1");
  assert.deepEqual(plain(d.invite.links.map((l) => l.cal)), ["c1", "c2"]);
  assert.equal(d.invite.links[0].link, link("c1", "a"));
  assert.equal(I.isCode(msg), true);
  assert.equal(I.isCode("scala://join?id=x"), false);
});

test("invites: damaged or foreign codes are refused; an unknown role falls back to member", () => {
  assert.equal(I.decode("scala://join?id=x").ok, false);
  assert.match(I.decode("fqinv1.@@@@").error, /isn't a Freequencies invite/);
  assert.match(I.decode("fqinv1.AAAAAAAAAA").error, /damaged/);
  const noTicket = I.encode({ links: [{ cal: "c", link: "scala://join?id=c&key=k" }] });
  assert.match(I.decode(noTicket).error, /damaged/);
  const odd = I.encode({ role: "god", links: [{ cal: "c", link: link("c", "a") }] });
  assert.equal(I.decode(odd).invite.role, "member");
});

test("invites: expiry is checked by the joining app, capped at 90 days", () => {
  const now = Date.UTC(2026, 11, 15);
  assert.equal(I.expiryOf(7, now), now + 7 * 86400000);
  assert.equal(I.expiryOf(0, now), now + 7 * 86400000);
  assert.equal(I.expiryOf(365, now), now + 90 * 86400000);
  assert.equal(I.expired({ exp: now }, now), true);
  assert.equal(I.expired({ exp: now + 1 }, now), false);
  assert.equal(I.expired({ exp: 0 }, now), false);
});

test("invites: status from the calendars' pending tickets, arrivals, and what to withdraw", () => {
  const now = 1000;
  const cals = { c1: { id: "c1", invites: { t1: "viewer", t3: "editor" } }, c2: { id: "c2", invites: { t2: "viewer" } } };
  const anchor = { ext: [
    it("invite", I.recordData({ forName: "Ana", role: "member", by: "Inês", exp: 2000 }, [{ cal: "c1", ticket: "t1" }, { cal: "c2", ticket: "t2" }]), "inv-ana"),
    it("invite", I.recordData({ forName: "Bo", role: "organiser", exp: 500 }, [{ cal: "c1", ticket: "t3" }]), "inv-bo"),
    it("invite", I.recordData({ forName: "Cy", exp: 2000 }, [{ cal: "c1", ticket: "gone" }]), "inv-cy"),
    it("invite", I.recordData({ forName: "Di", exp: 2000 }, [{ cal: "c1", ticket: "used" }]), "inv-di"),
    it("joined", I.joinedData("Diana", "inv-di"), "j1", "0xdi"),
  ] };
  const list = plain(I.invitesOf(anchor, cals, now));
  assert.deepEqual(list.map((x) => [x.d.for, x.status]), [["Ana", "waiting"], ["Bo", "expired"], ["Di", "joined"], ["Cy", "used"]]);
  assert.equal(list[2].joined.name, "Diana");
  assert.equal(list[0].d.tickets.length, 2);
  // only Bo's pending ticket is past its date; only where I can withdraw
  assert.deepEqual(plain(I.toWithdraw(anchor, cals, now, () => true)), [{ cal: "c1", ticket: "t3" }]);
  assert.deepEqual(plain(I.toWithdraw(anchor, cals, now, () => false)), []);
  assert.equal(I.saidHello(anchor, "0xdi"), true);
  assert.equal(I.saidHello(anchor, "0xana"), false);
});

test("invites: people are the home calendar's members, named by what they said when they joined", () => {
  const home = { id: "c1", owner: "0xo", roles: { "0xe": "editor", "0xv": "viewer", "0xw": "viewer", "0xa": "admin" } };
  const anchor = { ext: [
    it("invite", I.recordData({ forName: "Wanda" }, [{ cal: "c1", ticket: "t" }]), "inv-w"),
    it("joined", I.joinedData("Vic", ""), "j1", "0xv"),
    it("joined", I.joinedData("", "inv-w"), "j2", "0xw"),
    it("joined", I.joinedData("Inês", ""), "j3", "0xo"),
  ] };
  const ps = plain(I.peopleOf(home, anchor));
  assert.deepEqual(ps.map((p) => [p.name, p.title]), [["Inês", "Organiser · owner"], ["", "Organiser"], ["", "Organiser"], ["Vic", "Member"], ["Wanda", "Member"]]);
  assert.equal(ps[0].owner, true);
  assert.deepEqual(plain(I.peopleOf(null, anchor)), []);
});

test("invites: strangers are people who wrote without a role; anchors and open calendars are spotted", () => {
  const cals = [{ id: "c1", owner: "0xo", roles: { "0xm": "viewer" }, open: false }, { id: "c2", owner: "0xo", roles: {} }];
  const events = [
    { id: "e1", calendarId: "c1", creatorId: "0xo", ext: [{ author: "0xm" }, { author: "0xs" }] },
    { id: "e2", calendarId: "c2", creatorId: "0xs2" },
    { id: "e3", calendarId: "other", creatorId: "0xnope" },
  ];
  assert.deepEqual(plain(I.strangersOf(cals, events, null).map((s) => s.addr)), ["0xs", "0xs2"]);
  assert.deepEqual(plain(I.openCals(cals).map((c) => c.id)), ["c2"]);
  const a = Object.assign({ id: "a", calendarId: "c2" }, I.anchorEvent("Freequencies"));
  assert.equal(I.isAnchor(a), true);
  assert.equal(I.anchorOf([{ id: "x", calendarId: "c1" }, a], ["c1", "c2"]).id, "a");
  assert.equal(I.anchorOf([a], ["c1"]), null);
  assert.equal(I.homeCal(cals, a, () => "0xo").id, "c2");
  assert.equal(I.homeCal(cals, null, () => "0xo").id, "c1");
  assert.equal(I.homeCal(cals, null, () => "0xm"), null);
});
