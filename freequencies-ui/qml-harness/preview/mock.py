"""Mock Basecamp bridge for the offscreen preview: scala, loam_core, kith, whisperbox_core, with seeded Lisbon data."""
import json, os, sys, time, random, string, datetime as dt
from PySide6.QtCore import QObject, Slot, QTimer
from PySide6.QtQml import QJSValue

HERE = os.path.dirname(os.path.abspath(__file__))
ME = "0xme00000000000000000000000000000000000001"
OTHER = "0xines000000000000000000000000000000000002"

def ms(y, mo, d, h=0, mi=0):
    return int(dt.datetime(y, mo, d, h, mi).timestamp() * 1000)

SCHEMA = [
    {"key": "status", "label": "Status", "type": "enum", "options": ["Hold", "Confirmed", "Cancelled"]},
    {"key": "venue", "label": "Venue", "type": "text"},
    {"key": "type", "label": "Type", "type": "enum", "options": ["Club night", "Concert", "Residency", "Other"]},
]
CALS = [
    {"id": "cal-freq", "name": "Freequencies", "schema": SCHEMA, "owner": ME, "authorAddr": ME, "roles": {OTHER: "editor"}, "collab": True, "open": True, "color": "#6ef600", "encryptionKey": "k1"},
    {"id": "cal-coll", "name": "Lisbon collectives", "schema": SCHEMA, "owner": OTHER, "authorAddr": ME, "roles": {ME: "editor"}, "collab": True, "open": True, "color": "#4aa8ff"},
    {"id": "cal-pub", "name": "Freequencies (public)", "schema": [], "owner": ME, "authorAddr": ME, "roles": {}, "collab": False, "open": False, "color": "#6ef600"},
    {"id": "cal-home", "name": "Personal", "schema": [], "owner": ME, "authorAddr": ME, "roles": {}, "collab": False, "open": True, "color": "#888"},
]
_ctr = [0]
def ext(ns, kind, target, data, id=None, author=ME, wall=None):
    _ctr[0] += 1
    return {"id": id or ("x" + str(_ctr[0])), "ns": ns, "kind": kind, "target": target, "author": author,
            "hlc": {"wall": wall or ms(2026, 11, 10, 12, _ctr[0] % 60), "ctr": 0}, "data": data}

def F(t, kind, data, **kw): return ext("xyz.freequencies", kind, t, data, **kw)

E25 = "ev-25nov"
EVENTS = [
    {"id": E25, "calendarId": "cal-freq", "title": "Freequencies 02", "startTime": ms(2026, 11, 25, 17), "endTime": ms(2026, 11, 25, 23),
     "creatorId": ME, "fields": {"status": "Confirmed", "venue": "Damas", "type": "Concert"},
     "description": "19h conversation: the challenges of organising culture today, with three Lisbon artists and promoters.\nInstall station by the bar. Bring laptops.",
     "rsvps": {ME: "going", OTHER: "going", "0xa": "going", "0xb": "maybe", "0xc": "going"},
     "attachments": [{"name": "EVENTO-02_poster.png", "mime": "image/png", "size": 812345, "storageCid": "zDvZRwzm2poster", "blobId": "b1"},
                     {"name": "Damas_tech_rider.pdf", "mime": "application/pdf", "size": 120400, "storageCid": "zDvZRwzm3rider", "blobId": "b2"}],
     "ext": [
        F(E25, "artist", {"name": "Perolidade", "status": "confirmed", "fee": 250, "currency": "EUR", "set": "20:00", "contact": "k1", "book": "bk1"}),
        F(E25, "artist", {"name": "Oseias", "status": "confirmed", "fee": 300, "currency": "EUR", "set": "21:15", "contact": "k2", "book": "bk1"}),
        F(E25, "artist", {"name": "Collective Unconscious", "status": "confirmed", "fee": 200, "currency": "EUR", "set": "17:00"}),
        F(E25, "artist", {"name": "Post Carbon", "status": "asked", "fee": 150, "currency": "EUR", "set": "22:15"}),
        F(E25, "crew", {"name": "Lola", "role": "Door", "status": "confirmed", "call": "16:30"}, id="crew1"),
        F(E25, "crew", {"name": "Ines", "role": "Sound", "status": "confirmed", "call": "15:00"}, id="crew2"),
        F(E25, "crew", {"name": "", "role": "Bar", "status": "asked"}, id="crew3"),
        F(E25, "checkin", {"crew": "crew2", "at": ms(2026, 11, 25, 15, 4)}, id="checkin:crew2:aa"),
        F(E25, "tags", {"tags": ["live coding", "talk", "free entry"]}, id="tags:" + E25),
        F(E25, "tickets", {"url": "https://lu.ma/freequencies-02", "sold": 142, "capacity": 180, "price": 0, "currency": "EUR"}, id="tickets:" + E25),
        F(E25, "gear", {"item": "CDJ-3000 ×2", "done": True}, id="gear1"),
        F(E25, "gear", {"item": "DJM-900 mixer", "done": True}, id="gear2"),
        F(E25, "gear", {"item": "Projector + HDMI run to booth", "done": False}, id="gear3"),
        F(E25, "gear", {"item": "Install station: 2 laptops, power strip", "done": False}, id="gear4"),
        F(E25, "task", {"text": "Announce line-up on IG", "due": ms(2026, 11, 18, 18), "cat": "social", "done": True}, id="t1"),
        F(E25, "task", {"text": "Send PR to local press", "due": ms(2026, 11, 20, 12), "cat": "comms", "done": False}, id="t2"),
        F(E25, "task", {"text": "Pay Damas deposit", "due": ms(2026, 11, 17, 12), "cat": "payment", "done": False}, id="t3"),
        F(E25, "task", {"text": "Countersign Oseias contract", "due": ms(2026, 11, 22, 12), "cat": "contract", "done": False}, id="t4"),
        F(E25, "budget", {"label": "Logos support", "amount": 2000, "currency": "EUR", "dir": "in"}, id="b1"),
        F(E25, "budget", {"label": "Bar share", "amount": 450, "currency": "EUR", "dir": "in"}, id="b2"),
        F(E25, "budget", {"label": "Venue", "amount": 400, "currency": "EUR", "dir": "out"}, id="b3"),
        F(E25, "budget", {"label": "Posters + print", "amount": 120, "currency": "EUR", "dir": "out"}, id="b4"),
        F(E25, "budget", {"label": "Sound hire", "amount": 220, "currency": "EUR", "dir": "out"}, id="b5"),
        F(E25, "post", {"text": "Line-up reveal carousel", "when": ms(2026, 11, 19, 18), "channel": "Instagram", "done": False}, id="p1"),
        F(E25, "post", {"text": "Day-of story: install station", "when": ms(2026, 11, 25, 12), "channel": "Instagram", "done": False}, id="p2"),
        F(E25, "poster", {"url": "file://" + os.path.join(HERE, "poster-02.png")}, id="poster:" + E25),
        ext("scala", "comment", E25, {"text": "Damas confirmed the bar share. Doors 17h."}, author=OTHER),
        ext("scala", "comment", E25, {"text": "Post Carbon to confirm by Friday."}, author=ME),
     ]},
    {"id": "ev-7oct", "calendarId": "cal-freq", "title": "Freequencies 01", "startTime": ms(2026, 10, 7, 18), "endTime": ms(2026, 10, 7, 23),
     "creatorId": ME, "fields": {"status": "Confirmed", "venue": "Damas", "type": "Concert"}, "rsvps": {},
     "ext": [F("ev-7oct", "artist", {"name": "SoundPreta", "status": "confirmed", "set": "18:00"}),
             F("ev-7oct", "artist", {"name": "Rezmorah", "status": "confirmed", "set": "20:00"}),
             F("ev-7oct", "artist", {"name": "Van Der", "status": "confirmed", "set": "21:00"}),
             F("ev-7oct", "artist", {"name": "TopLap.pt", "status": "confirmed", "set": "22:00"}),
             F("ev-7oct", "tickets", {"sold": 95, "capacity": 150, "price": 0}, id="tickets:ev-7oct"),
             F("ev-7oct", "poster", {"url": "file://" + os.path.join(HERE, "poster-01.png")}, id="poster:ev-7oct")]},
    {"id": "ev-dec", "calendarId": "cal-freq", "title": "Freequencies 03 · closing", "startTime": ms(2026, 12, 17, 18), "endTime": ms(2026, 12, 17, 23, 30),
     "creatorId": ME, "fields": {"status": "Hold", "venue": "Damas", "type": "Concert"}, "rsvps": {},
     "ext": [F("ev-dec", "tags", {"tags": ["closing", "integration report"]}, id="tags:ev-dec")]},
    {"id": "ev-rq", "calendarId": "cal-coll", "title": "Rádio Quântica night", "startTime": ms(2026, 11, 21, 23), "endTime": ms(2026, 11, 22, 5),
     "creatorId": OTHER, "fields": {"status": "Confirmed", "venue": "Lounge", "type": "Club night"}, "rsvps": {},
     "ext": [F("ev-rq", "artist", {"name": "SoundPreta", "status": "confirmed", "set": "01:00"}, author=OTHER),
             F("ev-rq", "tags", {"tags": ["techno", "radio"]}, id="tags:ev-rq", author=OTHER)]},
    {"id": "ev-zdb", "calendarId": "cal-coll", "title": "Live coding jam", "startTime": ms(2026, 11, 25, 21), "endTime": ms(2026, 11, 26, 1),
     "creatorId": OTHER, "fields": {"status": "Hold", "venue": "Damas", "type": "Other"}, "rsvps": {},
     "ext": [F("ev-zdb", "artist", {"name": "Post Carbon", "status": "asked"}, author=OTHER),
             F("ev-zdb", "tags", {"tags": ["live coding", "workshop"]}, id="tags:ev-zdb", author=OTHER)]},
    {"id": "ev-res", "calendarId": "cal-coll", "title": "Perolidade residency", "startTime": ms(2026, 11, 6, 23), "endTime": ms(2026, 11, 7, 4),
     "creatorId": OTHER, "fields": {"status": "Confirmed", "venue": "Musicbox", "type": "Residency"}, "rsvps": {},
     "recur": {"freq": "weekly", "interval": 2, "until": ms(2026, 12, 31)},
     "ext": [F("ev-res", "artist", {"name": "Perolidade", "status": "confirmed", "set": "00:30"}, author=OTHER)]},
    {"id": "ev-fund", "calendarId": "cal-coll", "title": "Quinta do Mocho fundraiser", "startTime": ms(2026, 11, 28, 16), "endTime": ms(2026, 11, 28, 22),
     "creatorId": OTHER, "fields": {"status": "Hold", "venue": "Quinta do Mocho", "type": "Other"}, "rsvps": {},
     "ext": [F("ev-fund", "tags", {"tags": ["fundraiser", "outdoor"]}, id="tags:ev-fund", author=OTHER)]},
    {"id": "ev-canc", "calendarId": "cal-coll", "title": "Ambient Sunday", "startTime": ms(2026, 11, 22, 17), "endTime": ms(2026, 11, 22, 21),
     "creatorId": OTHER, "fields": {"status": "Cancelled", "venue": "Lounge", "type": "Concert"}, "rsvps": {},
     "ext": [F("ev-canc", "tags", {"tags": ["ambient"]}, id="tags:ev-canc", author=OTHER)]},
    {"id": "pub-" + E25, "calendarId": "cal-pub", "title": "Freequencies 02", "startTime": ms(2026, 11, 25, 17), "endTime": ms(2026, 11, 25, 23), "fields": {}, "ext": []},
]
EVENTS[0]["ext"].append(F(E25, "public", {"calendar": "cal-pub"}, id="public:" + E25 + ":abc"))
EVENTS[0]["ext"].append(F(E25, "file", {"cid": "zDvZRwzm2poster", "visibility": "public"}, id="file:" + E25 + ":zDvZRwzm2poster"))

# FQ_MOCK_NETWORK=1: a Lisboa calendar with the Network anchor, venues with coordinates, the artist
# pool and some activity from someone else (for the map, the pool and the alerts).
if os.environ.get("FQ_MOCK_NETWORK"):
    CALS.append({"id": "cal-lisboa", "name": "Lisboa", "schema": SCHEMA + [{"key": "fq_community", "label": "Freequencies community calendar", "type": "text"},
                 {"key": "fq_network", "label": "Freequencies network", "type": "text"}], "owner": OTHER, "authorAddr": ME, "roles": {ME: "editor"}, "collab": True, "open": True, "color": "#ff4fa3"})
    NA = "ev-network"
    now = int(time.time() * 1000)
    def N(kind, data, id, author=ME, ago=0): return ext("xyz.freequencies", kind, NA, data, id=id, author=author, wall=now - ago)
    CONSENT = ["This is me, and promoters may contact me about gigs"]
    today = dt.date.today().isoformat()
    EVENTS.append({"id": NA, "calendarId": "cal-lisboa", "title": "Freequencies network", "startTime": ms(2000, 1, 1, 12), "endTime": ms(2000, 1, 1, 13), "allDay": True,
                   "creatorId": OTHER, "fields": {"fq_network": "anchor"}, "rsvps": {}, "ext": [
        N("venue", {"name": "Damas", "area": "Graça", "capacity": 200, "coords": "38.7183, -9.1285"}, "v1"),
        N("venue", {"name": "Musicbox", "area": "Cais do Sodré", "capacity": 450, "coords": "38.7071, -9.1446"}, "v2", OTHER),
        N("venue", {"name": "Lounge", "area": "Cais do Sodré", "coords": "38.7076, -9.1437"}, "v3", OTHER),
        N("venue", {"name": "Lux Frágil", "area": "Santa Apolónia", "capacity": 1200, "coords": "38.7146, -9.1225"}, "v4", OTHER),
        N("venue", {"name": "Quinta do Mocho", "area": "Sacavém", "outdoor": "Yes", "coords": "38.7848, -9.1036"}, "v5", OTHER),
        N("venue", {"name": "ZDB", "area": "Bairro Alto"}, "v6", OTHER),
        N("pool", {"name": "Perolidade", "pronouns": "she/her", "does": ["DJ", "Live"], "genres": "afro-house, gqom", "based": "Amadora", "contact": "@perolidade",
                   "links": "https://soundcloud.com/example", "open": ["Club nights", "B2B / collabs"], "gigs": "Regular", "self": ["Woman", "Black"],
                   "words": "Kuduro kid turned selector. I play loud and I want the floor to feel safe.", "consent": CONSENT, "updated": today}, "pl1", OTHER),
        N("pool", {"name": "Rezmorah", "pronouns": "they/them", "does": ["Live", "Sound art"], "genres": "ambient, noise", "based": "Lisboa", "contact": "rez@example.org",
                   "open": ["Being mentored", "Daytime / all-ages"], "gigs": "Just starting", "self": ["Non-binary", "Neurodivergent"], "access": "A quiet room before the set.",
                   "fee": "ask me", "consent": CONSENT, "updated": today}, "pl2", "0xc"),
        N("pool", {"name": "Van Der", "does": ["DJ"], "genres": "electro", "based": "Porto", "contact": "@vander", "gigs": "Touring", "consent": CONSENT, "updated": "2025-03-01"}, "pl3", "0xd"),
        N("post", {"type": "Selling", "topic": "Gear", "title": "Juno-60", "price": "900€", "status": "Open"}, "p1", ME, 86400000),
        N("answer", {"post": "p1", "text": "Is it still there? Can I try it on Saturday?"}, "a1", OTHER, 3600000),
        # the same artist added twice by me (ADR 0019: spot and remove duplicates)
        N("pool", {"name": "Maria Paula", "does": ["DJ"], "contact": "@mp", "self": ["Woman", "Black"], "consent": CONSENT, "updated": today}, "pl4"),
        N("pool", {"name": "Maria  Paula", "does": ["DJ"], "contact": "@mp", "consent": CONSENT, "updated": today}, "pl5"),
        # trocas (ADR 0022): a board offer and a need with no money
        N("post", {"type": "Offering", "topic": "Skills", "title": "I can fix cables and patch bays", "offer": "an afternoon of soldering", "want": "nothing", "contact": "@solda", "status": "Open"}, "p2", OTHER, 7200000),
        N("post", {"type": "Looking for", "topic": "Space", "title": "A room to rehearse on Sundays", "contact": "@rez", "status": "Open"}, "p3", "0xc", 5400000),
        N("gear", {"item": "Pioneer DJM-900", "qty": 1, "owner": "Damas", "contact": "@damas"}, "g1", OTHER),
        # ideas for the app (ADR 0022)
        N("idea", {"title": "Share a line-up as an Instagram story", "text": "So we don't have to redo it in Canva."}, "i1", OTHER, 9000000),
        N("idea", {"title": "Rides home after the night"}, "i2", ME, 4000000),
        N("idea-vote", {"idea": "i1"}, "iv1", OTHER), N("idea-vote", {"idea": "i1"}, "iv2", "0xc"), N("idea-vote", {"idea": "i2"}, "iv3", ME),
    ]})
    # and the same night added twice
    import copy
    _dup = copy.deepcopy(EVENTS[0]); _dup["id"] = EVENTS[0]["id"] + "-again"; _dup["ext"] = []; _dup["startTime"] += 3600000; _dup["endTime"] += 3600000
    EVENTS.append(_dup)

WB_FORMS = {}

BOOKS = [{"id": "bk1", "name": "Lisbon artists"}]
CONTACTS = {"bk1": [{"id": "k1", "name": {"display": "Perolidade"}}, {"id": "k2", "name": {"display": "Oseias"}},
                    {"id": "k3", "name": {"display": "SoundPreta"}}, {"id": "k4", "name": {"display": "Rezmorah"}},
                    {"id": "k5", "name": {"display": "Van Der"}}]}

def rid(): return "".join(random.choice(string.ascii_lowercase + string.digits) for _ in range(10))

class Bridge(QObject):
    def handle(self, module, method, a):
        if module == "freequencies_core":
            if method == "fetchFeed":
                path = os.environ.get("FQ_MOCK_ICS", "")
                if not path or not os.path.exists(path): return {"ok": False, "error": "fetch failed"}
                return {"ok": True, "id": a[0], "body": open(path, encoding="utf-8").read()}
            if method == "fetchWeather":
                # a made-up Open-Meteo answer: 16 days of hours from local midnight, a wet evening every third day
                import math
                start = dt.datetime.now().replace(hour=0, minute=0, second=0, microsecond=0)
                h = {"time": [], "temperature_2m": [], "precipitation_probability": [], "precipitation": [], "wind_speed_10m": [], "weather_code": []}
                for i in range(16 * 24):
                    t = start + dt.timedelta(hours=i); wet = (t.day % 3 == 0) and 17 <= t.hour <= 23
                    h["time"].append(t.strftime("%Y-%m-%dT%H:%M")); h["temperature_2m"].append(round(12 + 5 * math.sin((t.hour - 9) / 24 * 2 * math.pi), 1))
                    h["precipitation_probability"].append(70 if wet else 10); h["precipitation"].append(0.8 if wet else 0)
                    h["wind_speed_10m"].append(42 if wet else 14); h["weather_code"].append(63 if wet else (2 if t.hour % 5 else 0))
                off = int(-time.timezone if not time.daylight else -time.altzone)
                return {"ok": True, "body": json.dumps({"utc_offset_seconds": off, "hourly": h})}
            if method == "coreVersion": return "0.6.0"
            if method == "notify": print("NOTIFY", a); return {"ok": True}
            if method == "openLink": print("OPENLINK", a); return {"ok": True}
            if method == "importImage": print("IMPORTIMAGE", a); return {"ok": True, "path": a[0]}
            return ""
        if module == "scala":
            if method == "coreVersion": return "0.12.7"
            if method == "getIdentity": return ME
            if method == "hdState": return {"pending": 0, "error": ""}
            if method == "keycardState": return {"active": False}
            if method == "updateCalendarMeta":
                patch = json.loads(a[1])
                for c in CALS:
                    if c["id"] == a[0]: c.update(patch); return True
                return False
            if method == "deleteEvent":
                for i, e in enumerate(EVENTS):
                    if e["id"] == a[1] or e["id"] == a[0]: EVENTS.pop(i); return True
                return False
            if method == "createCalendar":
                cid = "cal-" + rid()
                CALS.append({"id": cid, "name": a[0], "color": a[1] or "#6ef600", "owner": ME, "authorAddr": ME, "roles": {}, "schema": [],
                             "encryptionKey": "k", "open": True, "collab": False})
                return cid
            if method == "importIcsFile":
                # like scala's importIcs: upsert by UID (fallback: FQ_MOCK_ICS when the path is missing)
                path = a[1] if os.path.exists(a[1]) else os.environ.get("FQ_MOCK_ICS", "")
                if not path or not os.path.exists(path): return {"imported": 0, "error": "cannot read file"}
                import re, datetime
                txt = open(path, encoding="utf-8").read().replace("\r\n", "\n").replace("\n ", "")
                n = 0
                for blk in txt.split("BEGIN:VEVENT")[1:]:
                    f = {}
                    for line in blk.split("END:VEVENT")[0].strip().split("\n"):
                        k, _, v = line.partition(":"); f[k.split(";")[0]] = v
                    def t(v): return int(datetime.datetime.strptime(v, "%Y%m%dT%H%M%SZ").replace(tzinfo=datetime.timezone.utc).timestamp() * 1000) if v else 0
                    ev = {"id": f.get("UID", rid()), "calendarId": a[0], "title": f.get("SUMMARY", ""), "description": f.get("DESCRIPTION", "").replace("\\n", "\n"),
                          "location": f.get("LOCATION", "").replace("\\,", ","), "startTime": t(f.get("DTSTART")), "endTime": t(f.get("DTEND")), "ext": []}
                    EVENTS[:] = [e for e in EVENTS if e["id"] != ev["id"]] + [ev]; n += 1
                return {"imported": n, "skipped": 0}
            if method == "generateShareLink": return "scala://join?id=" + a[0] + "&key=k&name=x"
            if method == "listCalendars": return CALS
            if method == "listAllEvents": return EVENTS
            if method == "getEvent":
                for e in EVENTS:
                    if e["id"] == a[0]: return e
                return None
            if method == "updateEvent":
                up = json.loads(a[0])
                for i, e in enumerate(EVENTS):
                    if e["id"] == up["id"]:
                        up["ext"] = e.get("ext", []); up["rsvps"] = e.get("rsvps", {}); EVENTS[i] = up; return up["id"]
                return ""
            if method == "createEvent":
                ev = json.loads(a[1]); ev["id"] = "ev-" + rid(); ev["calendarId"] = a[0]; ev["ext"] = []; ev["creatorId"] = ME
                EVENTS.append(ev); return ev["id"]
            if method == "putEvent":
                ev = json.loads(a[2]); ev["id"] = a[1]; ev["calendarId"] = a[0]; ev.setdefault("ext", [])
                for i, e in enumerate(EVENTS):
                    if e["id"] == a[1] and e["calendarId"] == a[0]: EVENTS[i] = ev; return a[1]
                EVENTS.append(ev); return a[1]
            if method == "postExt":
                item = json.loads(a[1]); item.setdefault("id", rid()); item["author"] = ME
                item["hlc"] = {"wall": int(time.time() * 1000), "ctr": 0}
                for e in EVENTS:
                    if e["id"] == item["target"]:
                        e["ext"] = [x for x in e.get("ext", []) if x["id"] != item["id"]] + [item]
                        return {"ok": True, "id": item["id"]}
                return {"ok": False, "error": "no such event"}
            if method == "deleteExt":
                for e in EVENTS:
                    n = len(e.get("ext", []))
                    e["ext"] = [x for x in e.get("ext", []) if x["id"] != a[1]]
                    if len(e["ext"]) != n: return {"ok": True}
                return {"ok": False}
            if method == "uploadAttachment": return "up:" + os.path.basename(a[1])
            if method == "downloadAttachment": return "dl:" + a[1]
            if method == "attachmentStatus":
                ref = a[0]
                if ref.startswith("dl:"):   # a download: posters map to the seeded images next to this file
                    p = os.path.join(HERE, "poster-02.png" if "poster" in ref else "poster-01.png")
                    return {"ok": True, "path": p}
                return {"ok": True, "cid": "zNEW" + rid(), "name": ref[3:] or "file.pdf", "mime": "application/pdf", "size": 1000, "blobId": "b9"}
            if method == "createInvite":   # a one-time ticket (Scala ADR 0022): pending until claimed or revoked
                t = "0xt" + rid(); link = "scala://join?id=" + a[0] + "&key=k&name=x&inv=" + "a" * 64
                for c in CALS:
                    if c["id"] == a[0]: c.setdefault("invites", {})[t] = a[1]; c.setdefault("inviteLinks", {})[t] = link
                return {"ok": True, "link": link, "ticket": t, "role": a[1]}
            if method == "revokeInvite":
                for c in CALS:
                    if c["id"] == a[0]: c.get("invites", {}).pop(a[1], None); c.get("inviteLinks", {}).pop(a[1], None)
                return True
            if method == "addMemberByIdentity":
                for c in CALS:
                    if c["id"] == a[0]: c.setdefault("roles", {})[a[1]] = a[2]
                return {"ok": True, "member": a[1]}
            if method == "removeMember":
                for c in CALS:
                    if c["id"] == a[0]: c.get("roles", {}).pop(a[1], None)
                return True
            return ""
        if module == "loam_core":
            if method == "listIdentities": return [{"id": "device", "kind": "device", "label": "This device", "address": ME}]
            if method == "getDefaultIdentityId": return "device"
            if method == "hdStatus": return {"exists": False, "unlocked": False}
            if method == "identityForContainer": return {"id": "device"}
            return ""
        if module == "kith":
            if method == "listBooks": return BOOKS
            if method == "listContacts": return CONTACTS.get(a[0], [])
        if module == "whisperbox_core":
            if method == "snapshot": return {"state": {"forms": WB_FORMS}, "creatorView": {"responses": {}}}
            if method == "createForm":
                d = json.loads(a[0]); fid = "f-" + rid(); WB_FORMS[fid] = d; return {"ok": True, "formId": fid}
            if method == "shareUri": return {"ok": True, "uri": "whisperbox://form/" + a[0]}
            if method == "formSummary":
                f = WB_FORMS.get(a[0], {}); return {"ok": True, "title": f.get("title", "Form"), "status": "open", "canRead": True, "responses": 2, "newResponses": 1}
            if method == "getDecryptedResponses":
                f = WB_FORMS.get(a[0], {}); qs = f.get("questions", [])
                return {"ok": True, "responses": [{"submittedAt": int(time.time() * 1000) - 3600e3,
                         "answers": [{"questionId": q.get("id"), "value": "Lola + 1" if i == 0 else "lola@example.org"} for i, q in enumerate(qs[:2])]}]}
        return ""

    @Slot(str, str, "QVariantList", QJSValue, int)
    def callModuleAsync(self, module, method, args, cb, timeout):
        res = self.handle(module, method, list(args))
        out = json.dumps(res)
        QTimer.singleShot(5, lambda: cb.call([out]))


