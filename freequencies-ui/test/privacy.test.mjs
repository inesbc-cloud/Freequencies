import assert from "node:assert/strict";
import fs from "node:fs";
import { load, plain } from "./load.mjs";
const P = load("privacy.js");
const I = load("i18n.js");

test("privacy: defaults lean private; saved switches win, junk is ignored", () => {
  assert.deepEqual(plain(P.prefs("")), { webImages: false, weather: true, listings: true, notifyDetails: false });
  assert.deepEqual(plain(P.prefs('{"webImages":true,"weather":"yes"}')), { webImages: true, weather: true, listings: true, notifyDetails: false });
  assert.deepEqual(plain(P.prefs("not json")), plain(P.prefs("")));
});
test("privacy: weather asks for a point rounded to about 1 km", () => {
  assert.deepEqual(plain(P.coarse({ lat: 38.713456, lon: -9.139876 })), { lat: 38.71, lon: -9.14 });
});
test("privacy: web pictures wait for a click unless switched on; local ones always show", () => {
  const p = P.prefs("");
  assert.equal(P.imageAllowed("https://evil.example/pixel.gif", p, {}), false);
  assert.equal(P.imageAllowed("https://evil.example/pixel.gif", p, { "https://evil.example/pixel.gif": true }), true);
  assert.equal(P.imageAllowed("https://evil.example/pixel.gif", P.prefs('{"webImages":true}'), {}), true);
  assert.equal(P.imageAllowed("file:///tmp/poster.png", p, {}), true);
  assert.equal(P.hostOf("https://user@Cdn.Example.org:8443/x.png"), "cdn.example.org");
  assert.equal(P.hostOf("ftp://x"), "");
});
test("privacy: notifications without details carry no names or text", () => {
  const p = P.prefs("");
  assert.deepEqual(plain(P.notifyText(p, "Ana commented on Secret Rave", "address is …", "alert")), ["Freequencies", "Something new: open ALERTS."]);
  assert.deepEqual(plain(P.notifyText(p, "Secret Rave", "starts in 1h", "soon")), ["Freequencies", "An event starts soon."]);
  assert.deepEqual(plain(P.notifyText(P.prefs('{"notifyDetails":true}'), "T", "B", "alert")), ["T", "B"]);
});
test("privacy: every switch and popup text has Portuguese", () => {
  const texts = [];
  P.SWITCHES.forEach((s) => texts.push(s.l, s.d));
  const qml = fs.readFileSync(new URL("../qml/fq/popups/PrivacyPopup.qml", import.meta.url), "utf8");
  for (const m of qml.matchAll(/Fq\.t\("((?:[^"\\]|\\.)*)"\)/g)) texts.push(JSON.parse('"' + m[1] + '"'));
  for (const m of qml.matchAll(/^\s+"((?:[^"\\]|\\.)*)",?\]?$/gm)) texts.push(JSON.parse('"' + m[1] + '"'));
  texts.push("Something new: open ALERTS.", "An event starts soon.", "show the poster (loads it from %1)");
  for (const t of texts) assert.ok(I.PT[t] !== undefined, "no PT for: " + t);
});
