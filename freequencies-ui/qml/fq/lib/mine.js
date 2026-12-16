.pragma library
// Your own entries (ADR 0019): find what you added and spot likely duplicates, so you can tidy up
// without asking anyone. Pure, no Qt.
//   norm(s)                    -> a name folded for comparison ("Maria  Paula" ~ "maria paula")
//   isMine(author, addrs)      -> true when author is one of my addresses
//   lookalikes(ev, nights)     -> other nights with the same name within a day and a half of ev
//   dupes(entries, keyOf)      -> { id: n } for entries whose folded key appears n > 1 times

function norm(s) {
    var x = String(s === undefined || s === null ? "" : s).toLowerCase()
    if (x.normalize) x = x.normalize("NFD").replace(/[̀-ͯ]/g, "")
    return x.replace(/[^a-z0-9]+/g, " ").trim()
}
function isMine(author, addrs) {
    if (!author) return false
    for (var i = 0; i < (addrs || []).length; i++) if (addrs[i] && addrs[i] === author) return true
    return false
}
var WINDOW = 36 * 3600 * 1000
function lookalikes(ev, nights) {
    if (!ev) return []
    var k = norm(ev.title), sid = ev.seriesId || ev.id
    if (!k) return []
    var seen = {}
    return (nights || []).filter(function (o) {
        var oid = o.seriesId || o.id
        if (!o || oid === sid || seen[oid]) return false
        if (norm(o.title) !== k || Math.abs((o.startTime || 0) - (ev.startTime || 0)) > WINDOW) return false
        seen[oid] = true; return true
    })
}
function dupes(entries, keyOf) {
    var count = {}, out = {}
    ;(entries || []).forEach(function (x) { var k = norm(keyOf(x)); if (k) count[k] = (count[k] || 0) + 1 })
    ;(entries || []).forEach(function (x) { var k = norm(keyOf(x)); if (k && count[k] > 1) out[x.id] = count[k] })
    return out
}
