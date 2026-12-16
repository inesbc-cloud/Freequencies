#include "freequencies_core_impl.h"

#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <ctime>
#include <deque>
#include <string>
#include <vector>
#include <nlohmann/json.hpp>
#include <spawn.h>
#include <sys/wait.h>
#include <sys/stat.h>
#include <algorithm>
#include <cctype>
#include <fstream>

extern char** environ;

using json = nlohmann::json;

namespace {
struct Feed { const char* id; const char* label; const char* url; };
// Official, published feeds only. Keep in step with SOURCES in freequencies-ui/qml/fq/lib/listings.js.
const Feed kFeeds[] = {
    { "luma-lisbon", "Luma", "https://api.lu.ma/ics/get?entity=discover&id=discplace-mgGFFo5EDdyekyE" },
};
const size_t kMaxBytes = 5 * 1024 * 1024;

const Feed* findFeed(const std::string& id) {
    for (const auto& f : kFeeds) if (id == f.id) return &f;
    return nullptr;
}

// curl is on every macOS and practically every Linux desktop; the URL is a fixed constant above
// (no user input reaches the command line).
std::string curlCommand(const char* url) {
#ifdef __APPLE__
    std::string curl = "/usr/bin/curl";
#else
    std::string curl = "curl";
#endif
    return curl + " -fsSL --max-time 30 --proto =https -A 'Freequencies/0.1 (+https://github.com/inesbc-cloud/Freequencies)' '" + url + "' 2>/dev/null";
}
}  // namespace

FreequenciesCoreImpl::FreequenciesCoreImpl() = default;
FreequenciesCoreImpl::~FreequenciesCoreImpl() = default;

std::string FreequenciesCoreImpl::coreVersion() const { return "0.6.0"; }

std::string FreequenciesCoreImpl::listFeeds() const {
    json out = json::array();
    for (const auto& f : kFeeds) out.push_back({ { "id", f.id }, { "label", f.label }, { "url", f.url } });
    return out.dump();
}

namespace {
// A coordinate from the view: a plain decimal number within [-lim, lim], nothing else.
bool parseCoord(const std::string& s, double lim, double& out) {
    if (s.empty() || s.size() > 24) return false;
    for (char c : s) if (!((c >= '0' && c <= '9') || c == '.' || c == '-' || c == '+')) return false;
    char* end = nullptr;
    out = std::strtod(s.c_str(), &end);
    return end && *end == '\0' && std::isfinite(out) && std::fabs(out) <= lim;
}
std::string readAll(const std::string& cmd, bool& tooBig, int& rc) {
    std::string body;
    tooBig = false; rc = -1;
    FILE* p = popen(cmd.c_str(), "r");
    if (!p) return body;
    char buf[16384];
    size_t n;
    while ((n = fread(buf, 1, sizeof buf, p)) > 0) {
        body.append(buf, n);
        if (body.size() > kMaxBytes) { tooBig = true; break; }
    }
    rc = pclose(p);
    return body;
}
}  // namespace

// Weather forecast from Open-Meteo (free, no key, no account): hourly for the next 16 days at one
// point. The URL is built here from two validated numbers, so nothing else can be fetched.
std::string FreequenciesCoreImpl::fetchWeather(const std::string& lat, const std::string& lon) {
    double la = 0, lo = 0;
    if (!parseCoord(lat, 90, la) || !parseCoord(lon, 180, lo)) return json{ { "ok", false }, { "error", "bad coordinates" } }.dump();
    char url[400];
    std::snprintf(url, sizeof url,
        "https://api.open-meteo.com/v1/forecast?latitude=%.4f&longitude=%.4f"
        "&hourly=temperature_2m,precipitation_probability,precipitation,wind_speed_10m,weather_code"
        "&timezone=auto&forecast_days=16", la, lo);
    bool tooBig = false; int rc = -1;
    std::string body = readAll(curlCommand(url), tooBig, rc);
    if (tooBig) return json{ { "ok", false }, { "error", "forecast too large" } }.dump();
    if (rc != 0 || body.find("\"hourly\"") == std::string::npos) return json{ { "ok", false }, { "error", "fetch failed" } }.dump();
    return json{ { "ok", true }, { "body", body } }.dump();
}

std::string FreequenciesCoreImpl::fetchFeed(const std::string& feedId) {
    const Feed* f = findFeed(feedId);
    if (!f) return json{ { "ok", false }, { "error", "unknown feed" } }.dump();
    FILE* p = popen(curlCommand(f->url).c_str(), "r");
    if (!p) return json{ { "ok", false }, { "error", "could not start curl" } }.dump();
    std::string body;
    char buf[16384];
    size_t n;
    while ((n = fread(buf, 1, sizeof buf, p)) > 0) {
        body.append(buf, n);
        if (body.size() > kMaxBytes) break;
    }
    int rc = pclose(p);
    if (body.size() > kMaxBytes) return json{ { "ok", false }, { "error", "feed too large" } }.dump();
    if (rc != 0 || body.find("BEGIN:VCALENDAR") == std::string::npos)
        return json{ { "ok", false }, { "error", "fetch failed" } }.dump();
    return json{ { "ok", true }, { "id", f->id }, { "body", body }, { "bytes", body.size() } }.dump();
}

namespace {
// Plain, short text for a notification: no control characters, at most `max` bytes, cut on a UTF-8
// character boundary.
std::string plainText(const std::string& in, size_t max) {
    std::string out;
    for (unsigned char c : in) {
        if (c == '\n' || c == '\r' || c == '\t') { out.push_back(' '); continue; }
        if (c < 0x20 || c == 0x7f) continue;
        out.push_back(static_cast<char>(c));
    }
    if (out.size() > max) {
        size_t cut = max;
        while (cut > 0 && (static_cast<unsigned char>(out[cut]) & 0xC0) == 0x80) --cut;
        out = out.substr(0, cut) + "\xE2\x80\xA6";   // …
    }
    return out;
}
std::deque<std::time_t> gRecent;   // when the last notifications went out (rate limit)

// Run a program with arguments (no shell) and wait for it; true if it exited with 0.
bool run(const std::vector<std::string>& args) {
    std::vector<char*> argv;
    for (const auto& a : args) argv.push_back(const_cast<char*>(a.c_str()));
    argv.push_back(nullptr);
    pid_t pid = 0;
    if (posix_spawnp(&pid, argv[0], nullptr, nullptr, argv.data(), environ) != 0) return false;
    int status = 0;
    if (waitpid(pid, &status, 0) < 0) return false;
    return WIFEXITED(status) && WEXITSTATUS(status) == 0;
}
}  // namespace

std::string FreequenciesCoreImpl::notify(const std::string& title, const std::string& body) {
    std::string t = plainText(title, 120), b = plainText(body, 240);
    if (t.empty()) t = "Freequencies";
    std::time_t now = std::time(nullptr);
    while (!gRecent.empty() && now - gRecent.front() > 60) gRecent.pop_front();
    if (gRecent.size() >= 10) return json{ { "ok", false }, { "error", "too many notifications" } }.dump();
    gRecent.push_back(now);
#ifdef __APPLE__
    // The texts are AppleScript arguments (item 1 / item 2 of argv), so nothing in them is run as script.
    bool ok = run({ "/usr/bin/osascript", "-e", "on run argv", "-e",
                    "display notification (item 2 of argv) with title \"Freequencies\" subtitle (item 1 of argv)",
                    "-e", "end run", t, b });
#else
    bool ok = run({ "notify-send", "--app-name=Freequencies", "--", t, b });
#endif
    return ok ? json{ { "ok", true } }.dump() : json{ { "ok", false }, { "error", "no notification service" } }.dump();
}

namespace {
std::deque<std::time_t> gLinks;   // when the last links were opened (rate limit)
// http(s) only, one printable ASCII token: what the view passes after its own check.
bool safeLink(const std::string& u) {
    if (u.size() < 10 || u.size() > 2048) return false;
    if (u.rfind("https://", 0) != 0 && u.rfind("http://", 0) != 0) return false;
    for (unsigned char c : u) if (c <= 0x20 || c >= 0x7f || c == '"' || c == '\\' || c == '`') return false;
    return true;
}
}  // namespace

std::string FreequenciesCoreImpl::openLink(const std::string& url) {
    if (!safeLink(url)) return json{ { "ok", false }, { "error", "not a web link" } }.dump();
    std::time_t now = std::time(nullptr);
    while (!gLinks.empty() && now - gLinks.front() > 60) gLinks.pop_front();
    if (gLinks.size() >= 20) return json{ { "ok", false }, { "error", "too many links" } }.dump();
    gLinks.push_back(now);
#ifdef __APPLE__
    bool ok = run({ "/usr/bin/open", url });
#else
    bool ok = run({ "xdg-open", url });
#endif
    return ok ? json{ { "ok", true } }.dump() : json{ { "ok", false }, { "error", "no browser" } }.dump();
}

namespace {
std::string lower(std::string x) { std::transform(x.begin(), x.end(), x.begin(), [](unsigned char c) { return std::tolower(c); }); return x; }
bool isFile(const std::string& p) { struct stat st; return stat(p.c_str(), &st) == 0 && S_ISREG(st.st_mode); }
bool mkdirs(const std::string& dir) {
    std::string cur;
    for (size_t i = 0; i < dir.size(); ++i) {
        cur.push_back(dir[i]);
        if ((dir[i] == '/' && i > 0) || i + 1 == dir.size()) { struct stat st; if (stat(cur.c_str(), &st) != 0 && mkdir(cur.c_str(), 0700) != 0) return false; }
    }
    return true;
}
std::string photosDir() {
    const char* home = std::getenv("HOME");
    if (!home || !*home) return "";
#ifdef __APPLE__
    return std::string(home) + "/Library/Application Support/Freequencies/photos";
#else
    const char* xdg = std::getenv("XDG_DATA_HOME");
    return (xdg && *xdg ? std::string(xdg) : std::string(home) + "/.local/share") + "/freequencies/photos";
#endif
}
std::string fnv(const std::string& s) { unsigned h = 2166136261u; for (unsigned char c : s) { h ^= c; h *= 16777619u; } char b[16]; std::snprintf(b, sizeof b, "%08x", h); return b; }
}  // namespace

std::string FreequenciesCoreImpl::importImage(const std::string& path) {
    if (path.empty() || path[0] != '/' || path.size() > 4096 || path.find('\0') != std::string::npos) return json{ { "ok", false }, { "error", "not a file" } }.dump();
    size_t dot = path.find_last_of('.');
    std::string ext = dot == std::string::npos ? "" : lower(path.substr(dot + 1));
    static const char* kExt[] = { "jpg", "jpeg", "png", "heic", "heif", "webp", "tif", "tiff", "gif" };
    if (std::find(std::begin(kExt), std::end(kExt), ext) == std::end(kExt)) return json{ { "ok", false }, { "error", "not an image" } }.dump();
    if (!isFile(path)) return json{ { "ok", false }, { "error", "not a file" } }.dump();
    std::string dir = photosDir();
    if (dir.empty() || !mkdirs(dir)) return json{ { "ok", false }, { "error", "no folder" } }.dump();
    struct stat st; stat(path.c_str(), &st);
    std::string base = fnv(path + "|" + std::to_string(static_cast<long long>(st.st_size)) + "|" + std::to_string(static_cast<long long>(st.st_mtime)));
#ifdef __APPLE__
    std::string out = dir + "/" + base + ".jpg";
    if (!isFile(out) && !run({ "/usr/bin/sips", "-s", "format", "jpeg", "-s", "formatOptions", "85", "-Z", "2400", path, "--out", out }))
        return json{ { "ok", false }, { "error", "couldn't read the picture" } }.dump();
#else
    if (ext != "jpg" && ext != "jpeg" && ext != "png") return json{ { "ok", false }, { "error", "use a JPEG or PNG" } }.dump();
    std::string out = dir + "/" + base + "." + (ext == "png" ? "png" : "jpg");
    if (!isFile(out)) {
        std::ifstream in(path, std::ios::binary); std::ofstream o(out, std::ios::binary);
        if (!in || !o) return json{ { "ok", false }, { "error", "couldn't copy" } }.dump();
        o << in.rdbuf();
    }
#endif
    return json{ { "ok", true }, { "path", out } }.dump();
}
