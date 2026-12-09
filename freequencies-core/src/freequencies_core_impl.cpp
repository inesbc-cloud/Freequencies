#include "freequencies_core_impl.h"

#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <nlohmann/json.hpp>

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

std::string FreequenciesCoreImpl::coreVersion() const { return "0.3.0"; }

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
