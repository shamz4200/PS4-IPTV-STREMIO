#include "stream_route.h"

#include <algorithm>
#include <cctype>

namespace streamroute {
    namespace {
        std::string lower(std::string s) {
            for (char &c: s) c = (char) std::tolower((unsigned char) c);
            return s;
        }
        std::string hostOf(const std::string &url) {
            size_t p = url.find("://");
            size_t b = p == std::string::npos ? 0 : p + 3;
            size_t e = url.find_first_of("/?#", b);
            std::string h = lower(url.substr(b, e == std::string::npos ? std::string::npos : e - b));
            size_t at = h.rfind('@');
            if (at != std::string::npos) h = h.substr(at + 1);
            size_t colon = h.find(':');
            if (colon != std::string::npos) h = h.substr(0, colon);
            return h;
        }
        std::string pathOf(const std::string &url) {
            size_t p = url.find("://");
            size_t b = p == std::string::npos ? 0 : url.find('/', p + 3);
            if (b == std::string::npos) return "";
            size_t e = url.find_first_of("?#", b);
            return lower(url.substr(b, e == std::string::npos ? std::string::npos : e - b));
        }
        bool endsRoute(const std::string &text, const std::string &word) {
            // route words as a suffix/marker, not a word inside a title ("Directors Cut" must not match)
            for (const std::string &pat: {"\xC2\xB7 " + word, "- " + word, "| " + word, "[" + word + "]",
                                          "(" + word + ")", "play \xC2\xB7 " + word}) {
                if (text.size() >= pat.size() && text.compare(text.size() - pat.size(), pat.size(), pat) == 0) return true;
                if (text.find(pat + "\n") != std::string::npos) return true;
            }
            return text == word;
        }
        // "proxy <name>" marker at the end of a line; returns the name ("" = none, "proxy" = unnamed)
        std::string proxyName(const std::string &text) {
            size_t at = text.rfind("proxy");
            while (at != std::string::npos) {
                // a route marker, not a title word: start, or after a separator ("Title \xC2\xB7 Proxy Cloady")
                bool boundary = at == 0 || text[at - 1] == '\n' || text[at - 1] == '[' || text[at - 1] == '('
                                || (at >= 2 && text.compare(at - 2, 2, "- ") == 0)
                                || (at >= 2 && text.compare(at - 2, 2, "| ") == 0)
                                || (at >= 3 && text.compare(at - 3, 3, "\xC2\xB7 ") == 0);
                size_t after = at + 5;
                if (boundary && (after >= text.size() || text[after] == ' ' || text[after] == '\n' || text[after] == ']')) {
                    size_t b = after;
                    while (b < text.size() && text[b] == ' ') b++;
                    size_t e = b;
                    while (e < text.size() && (std::isalnum((unsigned char) text[e]) || text[e] == '-' || text[e] == '_')) e++;
                    std::string name = text.substr(b, e - b);
                    // only a trailing marker counts (title words after it mean it is not the route label)
                    std::string rest = e < text.size() ? text.substr(e) : "";
                    if (rest.empty() || rest == "]" || rest == ")" || rest[0] == '\n') {
                        return name.empty() ? std::string("proxy") : name;
                    }
                }
                if (at == 0) break;
                at = text.rfind("proxy", at - 1);
            }
            return "";
        }
        std::string titleCase(std::string s) {
            if (!s.empty()) s[0] = (char) std::toupper((unsigned char) s[0]);
            return s;
        }
    }

    Route classify(const sources::StreamOption &o) {
        if (o.isTorrent()) return {Kind::Torrent, "Torrent", "torrent"};
        const std::string host = hostOf(o.url);
        const std::string path = pathOf(o.url);
        const std::string text = lower(o.name + "\n" + o.description);
        const bool proxyPath = path.find("/stalker-proxy") != std::string::npos
                               || path.find("/proxy") != std::string::npos;
        const std::string pname = proxyName(text);
        const bool railwayHost = host.find("railway.app") != std::string::npos;
        const bool cloadyHost = host.find("cloady.io") != std::string::npos || host.find("cloady") != std::string::npos;
        if (cloadyHost || pname == "cloady") return {Kind::ProxyCloady, "Proxy Cloady", "proxy-cloady"};
        if (railwayHost && (proxyPath || !pname.empty())) return {Kind::ProxyRailway, "Proxy Railway", "proxy-railway"};
        if (pname == "railway") return {Kind::ProxyRailway, "Proxy Railway", "proxy-railway"};
        if (!pname.empty() && pname != "proxy" && pname != "local") {
            return {Kind::Proxy, "Proxy " + titleCase(pname), "proxy-" + pname};
        }
        if (proxyPath || !pname.empty()) {
            // "Proxy local" on a Railway host is handled above; elsewhere it stays an honest generic Proxy.
            return {Kind::Proxy, "Proxy", "proxy"};
        }
        (void) endsRoute(lower(o.name), "direct");
        // a plain playable address the console fetches itself is a direct link, route-first
        return {Kind::Direct, "Direct", "direct"};
    }

    std::string label(const sources::StreamOption &o) { return classify(o).label; }
    std::string key(const sources::StreamOption &o) { return classify(o).key; }

    void sortForLive(std::vector<sources::StreamOption> &options) {
        auto rank = [](const sources::StreamOption &o) {
            switch (classify(o).kind) {
                case Kind::Direct: return 0;
                case Kind::ProxyCloady: return 1;
                case Kind::ProxyRailway: return 2;
                case Kind::Proxy: return 3;
                case Kind::Torrent: return 4;
                case Kind::Unknown: return 5;
            }
            return 5;
        };
        std::stable_sort(options.begin(), options.end(),
                         [&](const sources::StreamOption &a, const sources::StreamOption &b) {
                             return rank(a) < rank(b);
                         });
    }

    size_t choose(const std::vector<sources::StreamOption> &options, const std::string &rememberedKey) {
        if (options.empty()) return 0;
        if (!rememberedKey.empty()) {
            // rememberedKey may carry "<addonId>\x1F<routeKey>"
            std::string addon, route = rememberedKey;
            size_t sep = rememberedKey.find('\x1F');
            if (sep != std::string::npos) {
                addon = rememberedKey.substr(0, sep);
                route = rememberedKey.substr(sep + 1);
            }
            for (size_t i = 0; i < options.size(); i++) {
                if (key(options[i]) == route && (addon.empty() || options[i].addonId == addon)) return i;
            }
            for (size_t i = 0; i < options.size(); i++) {
                if (key(options[i]) == route) return i;
            }
        }
        return 0;
    }

    bool exactDuplicate(const sources::StreamOption &a, const sources::StreamOption &b) {
        if (a.addonId != b.addonId || a.url != b.url || a.userAgent != b.userAgent || a.headers != b.headers
            || a.name != b.name || a.description != b.description || a.filename != b.filename
            || a.videoSize != b.videoSize || a.videoHash != b.videoHash || a.bingeGroup != b.bingeGroup
            || a.countryLimited != b.countryLimited || a.subtitles.size() != b.subtitles.size()) {
            return false;
        }
        for (size_t i = 0; i < a.subtitles.size(); i++) {
            if (a.subtitles[i].url != b.subtitles[i].url || a.subtitles[i].lang != b.subtitles[i].lang
                || a.subtitles[i].label != b.subtitles[i].label) return false;
        }
        return true;
    }
}
