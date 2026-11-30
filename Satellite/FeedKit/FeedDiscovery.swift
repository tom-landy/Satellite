import Foundation

struct DiscoveredFeed: Hashable, Sendable, Identifiable {
    var url: URL
    var title: String
    var id: URL { url }
}

/// Finds the feed for whatever address someone pastes: a feed itself, a page that
/// declares its feeds, or a site with a feed at one of the usual paths.
enum FeedDiscovery {
    typealias Fetch = @Sendable (URL) async throws -> (Data, URL)

    static let commonPaths = ["feed", "rss", "feed.xml", "rss.xml", "atom.xml", "index.xml", "feed.json", "blog/feed", "rss/"]

    private static let linkTag = try! NSRegularExpression(pattern: "<link\\b[^>]*>", options: .caseInsensitive)
    private static let attribute = try! NSRegularExpression(
        pattern: "([a-zA-Z_:][-a-zA-Z0-9_:.]*)\\s*=\\s*(?:\"([^\"]*)\"|'([^']*)'|([^\\s\"'>]+))")
    private static let pageTitle = try! NSRegularExpression(pattern: "<title[^>]*>([\\s\\S]*?)</title>", options: .caseInsensitive)
    /// Unambiguous feed MIME types that are returned directly without an extra probe.
    private static let directFeedTypes: Set<String> = [
        "application/rss+xml", "application/atom+xml", "application/feed+json", "application/rdf+xml",
    ]
    /// Generic types that might be feeds or REST/oEmbed endpoints (verified before returning).
    private static let genericFeedTypes: Set<String> = [
        "application/json", "application/xml", "text/xml",
    ]

    /// Turns "example.com" into "https://example.com". Only accepts http(s) addresses.
    static func normalise(_ input: String) -> URL? {
        var s = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = s.lowercased()
        if lower.hasPrefix("feed://") {
            s = "https://" + s.dropFirst(7)
        } else if lower.hasPrefix("feed:") {
            s = String(s.dropFirst(5))
        }
        if !s.contains("://") { s = "https://" + s }
        guard let url = URL(string: s), url.isHTTP,
              let host = url.host, host.contains(".") || host == "localhost" else { return nil }
        return url
    }

    static func discover(_ input: String, fetch: @escaping Fetch = { try await FeedFetcher.fetchPage($0, timeout: 12) }) async throws -> [DiscoveredFeed] {
        guard let url = normalise(input) else { throw FeedError.badAddress }
        let (data, finalURL) = try await fetch(url)
        try Task.checkCancellation()
        if let feed = try? FeedParser.parse(data, url: finalURL), !(feed.title.isEmpty && feed.items.isEmpty) {
            return [DiscoveredFeed(url: finalURL, title: feed.title.isEmpty ? (finalURL.host ?? "") : feed.title)]
        }
        let html = String(decoding: data, as: UTF8.self)
        let declared = links(inHTML: html, base: finalURL)
        if !declared.isEmpty { return declared }

        // Check any generic <link rel="alternate" type="application/json|xml"> links by actually parsing them.
        let genericCandidates = links(inHTML: html, base: finalURL, includeGenericTypes: true)
        if !genericCandidates.isEmpty {
            var verified: [DiscoveredFeed] = []
            for candidate in genericCandidates {
                try Task.checkCancellation()
                if let (body, resolved) = try? await fetch(candidate.url),
                   let feed = try? FeedParser.parse(body, url: resolved),
                   !feed.items.isEmpty || !feed.title.isEmpty {
                    let title = feed.title.isEmpty ? candidate.title : feed.title
                    verified.append(DiscoveredFeed(url: resolved, title: title))
                }
            }
            if !verified.isEmpty { return verified }
        }

        guard let host = finalURL.host,
              let root = finalURL.originURL else { throw FeedError.noFeedFound }
        // Try the page's own path first (example.com:8080/blog/feed), then the site root.
        var bases = [root]
        if finalURL.path.count > 1, var comps = URLComponents(url: finalURL, resolvingAgainstBaseURL: true) {
            comps.query = nil
            comps.fragment = nil
            if !comps.path.hasSuffix("/") { comps.path += "/" }
            if let dir = comps.url, dir != root {
                bases.insert(dir, at: 0)
            }
        }
        var candidates: [URL] = []
        var seen = Set<URL>()
        for base in bases {
            for path in commonPaths {
                if let candidate = URL(string: path, relativeTo: base)?.absoluteURL, seen.insert(candidate).inserted {
                    candidates.append(candidate)
                }
            }
        }

        // Probe fallback paths in small concurrent batches, preserving priority order.
        let batchSize = 4
        for start in stride(from: 0, to: candidates.count, by: batchSize) {
            try Task.checkCancellation()
            let batch = Array(candidates[start..<min(start + batchSize, candidates.count)])
            let found = await withTaskGroup(of: (Int, DiscoveredFeed?).self) { group in
                for (offset, candidate) in batch.enumerated() {
                    group.addTask {
                        guard !Task.isCancelled,
                              let (body, resolved) = try? await fetch(candidate),
                              let feed = try? FeedParser.parse(body, url: resolved),
                              !feed.items.isEmpty || !feed.title.isEmpty else { return (offset, nil) }
                        return (offset, DiscoveredFeed(url: resolved, title: feed.title.isEmpty ? host : feed.title))
                    }
                }
                var hits: [(Int, DiscoveredFeed)] = []
                for await (offset, result) in group {
                    if let result { hits.append((offset, result)) }
                }
                return hits.min { $0.0 < $1.0 }?.1
            }
            if let found { return [found] }
        }
        throw FeedError.noFeedFound
    }

    /// Feeds a page declares with <link rel="alternate" type="application/rss+xml" href="...">.
    static func links(inHTML html: String, base: URL, includeGenericTypes: Bool = false) -> [DiscoveredFeed] {
        let allowed = includeGenericTypes ? genericFeedTypes : directFeedTypes
        let ns = html as NSString
        let fallbackTitle = pageTitle.firstMatch(in: html, range: NSRange(location: 0, length: ns.length))
            .map { ns.substring(with: $0.range(at: 1)).htmlInlineText } ?? (base.host ?? "")
        var found: [DiscoveredFeed] = []
        var seen = Set<URL>()
        for match in linkTag.matches(in: html, range: NSRange(location: 0, length: ns.length)) {
            let attrs = attributes(of: ns.substring(with: match.range))
            let rel = Set((attrs["rel"] ?? "").lowercased().split(separator: " ").map(String.init))
            let type = (attrs["type"] ?? "").lowercased().trimmingCharacters(in: .whitespaces)
            guard rel.contains("alternate"), allowed.contains(type),
                  let href = attrs["href"]?.decodingHTMLEntities.trimmingCharacters(in: .whitespaces), !href.isEmpty,
                  let url = URL(string: href, relativeTo: base)?.absoluteURL, url.isHTTP else { continue }
            // Many sites label the link just "RSS" or "Feed": the page's title says more.
            let declaredTitle = attrs["title"]?.htmlInlineText ?? ""
            let generic = ["", "rss", "atom", "feed", "rss feed", "atom feed", "json feed", "subscribe"]
            let title = generic.contains(declaredTitle.lowercased()) ? fallbackTitle : declaredTitle
            let lowerPath = url.path.lowercased()
            // Skip WordPress comments feeds and REST/oEmbed endpoints.
            if lowerPath.contains("/comments/") || title.lowercased().contains("comments feed")
                || lowerPath.contains("/wp-json/") || lowerPath.contains("oembed") { continue }
            if seen.insert(url).inserted {
                found.append(DiscoveredFeed(url: url, title: title))
            }
        }
        return found
    }

    private static func attributes(of tag: String) -> [String: String] {
        let ns = tag as NSString
        var out: [String: String] = [:]
        for m in attribute.matches(in: tag, range: NSRange(location: 0, length: ns.length)) {
            let key = ns.substring(with: m.range(at: 1)).lowercased()
            for group in 2...4 where m.range(at: group).location != NSNotFound {
                out[key] = ns.substring(with: m.range(at: group))
                break
            }
        }
        return out
    }
}
