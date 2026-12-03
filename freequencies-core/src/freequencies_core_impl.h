#pragma once

#include <string>
#include "logos_module_context.h"

/**
 * FreequenciesCoreImpl - the Freequencies view's background helper.
 *
 * Basecamp gives ui_qml views no network access, so the view asks this core module for the public
 * listings feeds it shows in its calendar (Luma's official "What's Happening in Lisbon" feed for
 * now) and for weather forecasts (Open-Meteo). The view names a feed by id, or gives two numbers for
 * the forecast; the addresses are fixed here, so nothing else can be fetched.
 *
 * Pure C++ (no Qt). Public methods are the module's API (logos-cpp-generator).
 */
class FreequenciesCoreImpl : public LogosModuleContext {
public:
    FreequenciesCoreImpl();
    ~FreequenciesCoreImpl() override;

    /// Module version, for the view's debug panel.
    std::string coreVersion() const;
    /// The feed ids this module can fetch, as a JSON array of {id, label, url}.
    std::string listFeeds() const;
    /// Fetch one feed by id. JSON: {"ok":true,"id":…,"body":"<ics text>","bytes":N} or {"ok":false,"error":…}.
    std::string fetchFeed(const std::string& feedId);
    /// Hourly forecast (next 16 days) from Open-Meteo at a point given as decimal strings.
    /// JSON: {"ok":true,"body":"<open-meteo json>"} or {"ok":false,"error":…}.
    std::string fetchWeather(const std::string& lat, const std::string& lon);
};
