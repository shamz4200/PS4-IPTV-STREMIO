// Shamz 1.2.5: route identity for a stream option (Direct / Proxy Railway / Proxy Cloady / other proxy / torrent).
// Host-testable, no platform calls. Never returns or logs a full address: only a short route label/key derived
// from the add-on's own route words and, for a proxy, the proxy host class.
#ifndef PS4IPTV_APP_STREAM_ROUTE_H
#define PS4IPTV_APP_STREAM_ROUTE_H

#include <cstddef>
#include <string>
#include <vector>

#include "source_types.h"

namespace streamroute {

    enum class Kind { Direct, ProxyRailway, ProxyCloady, Proxy, Torrent, Unknown };

    struct Route {
        Kind kind = Kind::Unknown;
        std::string label;   // "Direct", "Proxy Railway", "Proxy Cloady", "Proxy <name>", "Torrent"
        std::string key;     // stable, address-free: "direct", "proxy-railway", "proxy-cloady", "proxy-<name>"
    };

    Route classify(const sources::StreamOption &option);
    std::string label(const sources::StreamOption &option);
    std::string key(const sources::StreamOption &option);

    // Live display order: Direct, Proxy Cloady, Proxy Railway, other proxies, torrents.
    // Stable within each route, so add-on order and every option are preserved.
    void sortForLive(std::vector<sources::StreamOption> &options);

    // index of the remembered route in options (exact route key, same add-on preferred), else 0;
    // options.size() when empty. A remembered route that is gone falls back to the first option, never hides it.
    size_t choose(const std::vector<sources::StreamOption> &options, const std::string &rememberedKey);

    // only an exact repeat may be merged: same add-on, address, user agent, headers and every displayed /
    // playback-relevant field. Route variants and distinct quality/language rows are never duplicates.
    bool exactDuplicate(const sources::StreamOption &a, const sources::StreamOption &b);
}

#endif
