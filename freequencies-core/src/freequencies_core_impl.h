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
    /// Show a desktop notification (macOS Notification Centre via osascript, Linux via notify-send).
    /// Plain text only: control characters are dropped and both parts are cut short; the text goes
    /// to the program as arguments, never through a shell. At most 10 a minute.
    /// JSON: {"ok":true} or {"ok":false,"error":…}.
    std::string notify(const std::string& title, const std::string& body);
    /// Open a web link in the default browser (macOS `open`, Linux `xdg-open`). Basecamp's views can't
    /// open links themselves. Only http(s) addresses with no spaces or control characters, at most
    /// 2048 bytes; the address goes to the program as one argument, never through a shell. At most
    /// 20 a minute. JSON: {"ok":true} or {"ok":false,"error":…}.
    std::string openLink(const std::string& url);
    /// Make a picture the view can show and save (Promo photos): copies the image the person chose
    /// into Freequencies' own folder on this computer (never uploaded), as a JPEG at most 2400 px
    /// on its long side, so HEIC photos and very large files work too (macOS `sips`; elsewhere
    /// JPEG/PNG are copied as they are). The path must be an absolute path to an existing file
    /// with an image extension; it goes to the program as an argument, never through a shell.
    /// JSON: {"ok":true,"path":"/…/photos/<name>.jpg"} or {"ok":false,"error":…}.
    std::string importImage(const std::string& path);
};
