import assert from "node:assert/strict";
import { load, plain } from "./load.mjs";
const W = load("weather.js");
const N = load("network.js");
// Open-Meteo-shaped answer, Lisbon in winter (UTC+0) and a +1h zone.
const om = (off, rows) => JSON.stringify({ utc_offset_seconds: off, hourly: {
  time: rows.map((r) => r[0]), temperature_2m: rows.map((r) => r[1]), precipitation_probability: rows.map((r) => r[2]),
  precipitation: rows.map((r) => r[3]), wind_speed_10m: rows.map((r) => r[4]), weather_code: rows.map((r) => r[5]) } });

test("weather: parses Open-Meteo local times with the UTC offset", () => {
  const wx = W.parse(om(3600, [["2026-12-05T21:00", 11.4, 20, 0, 10, 2], ["bad", 1, 1, 1, 1, 1]]), 5);
  assert.equal(wx.at, 5); assert.equal(wx.hours.length, 1);
  assert.equal(wx.hours[0].t, Date.UTC(2026, 11, 5, 20));
  assert.equal(W.parse("not json"), null); assert.equal(W.parse('{"hourly":{}}'), null);
});
test("weather: a night's window — worst sky, temps, rain chance, total rain, wind; outside the forecast is null", () => {
  const rows = [];
  for (let h = 18; h < 24; h++) rows.push([`2026-12-05T${h}:00`, 10 + h - 18, h >= 22 ? 80 : 10, h >= 22 ? 1.5 : 0, h === 23 ? 45 : 12, h >= 22 ? 63 : 1]);
  const wx = W.parse(om(0, rows));
  const s = W.forWindow(wx, Date.UTC(2026, 11, 5, 20, 30), Date.UTC(2026, 11, 6, 2));
  assert.equal(s.hours, 4); assert.equal(s.tMin, 12); assert.equal(s.tMax, 15);
  assert.equal(s.pop, 80); assert.equal(s.rain, 3); assert.equal(s.wind, 45); assert.equal(s.kind.k, "rain");
  assert.deepEqual(plain(W.warnings(s).map((x) => x.k)), ["rain", "wind"]);
  assert.equal(W.forWindow(wx, Date.UTC(2026, 11, 9, 20), Date.UTC(2026, 11, 9, 23)), null);
  const calm = W.forWindow(wx, Date.UTC(2026, 11, 5, 18), Date.UTC(2026, 11, 5, 20));
  assert.equal(calm.kind.k, "part"); assert.deepEqual(plain(W.warnings(calm)), []);
});
test("weather: coordinates, range, outdoor nights, venue coords validated", () => {
  assert.deepEqual(plain(W.coordsOf(" 38.7139, -9.1334 ")), { lat: 38.7139, lon: -9.1334 });
  assert.equal(W.coordsOf("Lisbon"), null); assert.equal(W.coordsOf("99, 0"), null);
  const now = Date.UTC(2026, 11, 3);
  assert.equal(W.inRange(now + 86400000, now + 90000000, now), true);
  assert.equal(W.inRange(now + 20 * 86400000, now + 20 * 86400000 + 1, now), false);
  assert.equal(W.inRange(now - 10, now - 5, now), false);
  assert.equal(W.isOutdoor(["techno", "outdoor"], null), true);
  assert.equal(W.isOutdoor([], { d: { outdoor: "Partly" } }), true);
  assert.equal(W.isOutdoor([], { d: { outdoor: "No" } }), false);
  assert.match(N.clean("venue", { name: "Jardim", coords: "somewhere" }).error, /Coordinates/);
  assert.deepEqual(plain(N.clean("venue", { name: "Jardim", outdoor: "Yes", coords: "38.71, -9.13" }).data), { name: "Jardim", outdoor: "Yes", coords: "38.71, -9.13" });
});
test("weather: a day at a glance covers 08:00 to midnight local", () => {
  const rows = [];
  for (let h = 0; h < 24; h++) rows.push([`2026-12-05T${String(h).padStart(2, "0")}:00`, h, h < 8 ? 90 : 20, h < 8 ? 5 : 0, 10, h < 8 ? 65 : 0]);
  const off = -new Date(2026, 11, 5).getTimezoneOffset() * 60;
  const d = W.dayOf(W.parse(om(off, rows)), new Date(2026, 11, 5, 15).getTime());
  assert.equal(d.icon, "☀"); assert.equal(d.tMin, 8); assert.equal(d.tMax, 23); assert.equal(d.wet, false);
  assert.equal(W.dayOf(W.parse(om(off, rows)), new Date(2026, 11, 9).getTime()), null);
});
