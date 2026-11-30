import Foundation
#if canImport(FoundationXML)
import FoundationXML
#endif

/// Reads RSS 2.0, RSS 1.0 (RDF), Atom and JSON Feed. Synchronous: call it off the main actor.
enum FeedParser {
    /// `url` is the feed's own address, used to resolve relative links.
    static func parse(_ data: Data, url: URL? = nil) throws -> ParsedFeed {
        var feed = JSONFeed.looksLikeJSON(data) ? try JSONFeed.parse(data) : try XMLFeedParser.parse(data, url: url)
        if let url { feed.resolve(against: url) }
        feed.finish()
        return feed
    }
}

extension ParsedFeed {
    mutating func resolve(against base: URL) {
        func fix(_ url: URL?, _ against: URL) -> URL? {
            guard let url else { return nil }
            let resolved = url.scheme != nil
                ? url
                : URL(string: url.relativeString, relativeTo: against)?.absoluteURL
            guard let resolved, resolved.isHTTP else { return nil }
            return resolved
        }
        siteURL = fix(siteURL, base)
        if siteURL == nil {
            siteURL = base.originURL
        }
        iconURL = fix(iconURL, siteURL ?? base)
        for i in items.indices {
            items[i].link = fix(items[i].link, siteURL ?? base)
            let itemBase = items[i].link ?? siteURL ?? base
            items[i].imageURL = fix(items[i].imageURL, itemBase)
            items[i].audioURL = fix(items[i].audioURL, itemBase)
        }
    }

    /// Fills in the fields derived from each item's HTML, and stable ids for items without one.
    mutating func finish() {
        func safeHTTP(_ url: URL?) -> URL? {
            guard let url else { return nil }
            return url.scheme == nil || url.isHTTP ? url : nil
        }
        title = title.htmlInlineText
        summary = summary.htmlPlainText
        siteURL = safeHTTP(siteURL)
        iconURL = safeHTTP(iconURL)
        var seen = Set<String>()
        items = items.compactMap { item in
            var item = item
            item.link = safeHTTP(item.link)
            item.imageURL = safeHTTP(item.imageURL)
            item.audioURL = safeHTTP(item.audioURL)
            item.title = item.title.htmlInlineText
            let text = item.bodyHTML.htmlPlainText
            item.wordCount = HTMLText.wordCount(text)
            item.excerpt = HTMLText.excerpt(fromPlainText: text)
            if item.imageURL == nil {
                item.imageURL = HTMLText.firstImage(in: item.bodyHTML, base: item.link ?? siteURL)
            }
            if item.title.isEmpty {
                item.title = HTMLText.excerpt(fromPlainText: text, limit: 80)
            }
            if item.id.isEmpty {
                item.id = item.link?.absoluteString ?? (item.title + (item.date.map { "\($0.timeIntervalSince1970)" } ?? ""))
            }
            guard !item.id.isEmpty, !(item.title.isEmpty && text.isEmpty), seen.insert(item.id).inserted else { return nil }
            return item
        }
    }
}

enum FeedURL {
    static func parse(_ string: String) -> URL? {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return URL(string: trimmed)
            ?? URL(string: trimmed.addingPercentEncoding(withAllowedCharacters: .urlFragmentAllowed) ?? "")
    }
}

private final class XMLFeedParser: NSObject, XMLParserDelegate {
    private enum Kind { case unknown, rss, rdf, atom }

    private let initialBase: URL?
    private var kind = Kind.unknown
    private var feed = ParsedFeed()
    private var feedAuthor = ""
    private var item: ParsedItem?
    private var stack: [String] = []
    /// Tracks explicit `xml:base` inheritance per open XML element (nil when no `xml:base` is in scope).
    private var explicitBaseStack: [URL?] = []
    private var text = ""
    /// Depth of the element whose children are being kept as HTML markup, if any.
    /// Atom's type="xhtml" content arrives as XML elements, and some RSS feeds put
    /// unescaped HTML in descriptions; both are rebuilt into an HTML string.
    private var markupDepth: Int?
    private var markupType: String?
    private var markupHadChildren = false

    private static let markupContainers: Set<String> = [
        "title", "description", "summary", "content", "content:encoded", "subtitle", "media:description",
    ]
    private static let voidElements: Set<String> = [
        "area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "source", "track", "wbr",
    ]

    init(baseURL: URL?) {
        self.initialBase = baseURL
    }

    static func parse(_ data: Data, url: URL?) throws -> ParsedFeed {
        let delegate = XMLFeedParser(baseURL: url)
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.shouldProcessNamespaces = false
        parser.shouldResolveExternalEntities = false
        let ok = parser.parse()
        guard delegate.kind != .unknown else { throw FeedError.notAFeed }
        // A feed that breaks partway (a stray HTML entity, a truncated download) still
        // gives whatever was read before the break.
        if !ok && delegate.feed.items.isEmpty { throw parser.parserError ?? FeedError.notAFeed }
        if !delegate.feedAuthor.isEmpty {
            for i in delegate.feed.items.indices where delegate.feed.items[i].author.isEmpty {
                delegate.feed.items[i].author = delegate.feedAuthor
            }
        }
        return delegate.feed
    }

    private var currentExplicitBase: URL? { explicitBaseStack.last ?? nil }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName: String?, attributes: [String: String] = [:]) {
        let name = elementName.lowercased()
        var nextBase = currentExplicitBase
        if let rawBase = attributes["xml:base"]?.trimmingCharacters(in: .whitespacesAndNewlines), !rawBase.isEmpty {
            let parentBase = nextBase ?? initialBase
            if let resolved = URL(string: rawBase, relativeTo: parentBase)?.absoluteURL, resolved.isHTTP {
                nextBase = resolved
            } else if let direct = FeedURL.parse(rawBase), direct.isHTTP {
                nextBase = direct
            }
        }
        explicitBaseStack.append(nextBase)

        if let depth = markupDepth, stack.count >= depth {
            markupHadChildren = true
            stack.append(name)
            var tag = "<" + elementName
            for (key, value) in attributes.sorted(by: { $0.key < $1.key }) where !key.hasPrefix("xmlns") {
                tag += " \(key)=\"\(value.escapedHTML)\""
            }
            text += tag + ">"
            return
        }
        stack.append(name)
        text = ""

        if stack.count == 1 {
            switch name {
            case "rss", "channel": kind = .rss
            case "rdf:rdf": kind = .rdf
            case "feed": kind = .atom
            default: break
            }
        }

        switch name {
        case "item", "entry":
            item = ParsedItem()
            if let about = attributes["rdf:about"] { item?.id = about }
        case "enclosure":
            attach(attributes["url"], type: attributes["type"])
        case "link" where attributes["href"] != nil:
            atomLink(attributes)
        case "media:content":
            let isImage = attributes["medium"] == "image" || (attributes["type"] ?? "").hasPrefix("image/")
                || (attributes["type"] == nil && attributes["medium"] == nil && Self.looksLikeImage(attributes["url"]))
            if isImage { setImage(attributes["url"], preferred: false) }
        case "media:thumbnail":
            setImage(attributes["url"], preferred: false)
        case "itunes:image":
            setImage(attributes["href"] ?? attributes["url"], preferred: false)
        default:
            break
        }

        if Self.markupContainers.contains(name) {
            markupDepth = stack.count
            markupType = attributes["type"]?.lowercased()
            markupHadChildren = false
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if let depth = markupDepth, stack.count > depth {
            text += string.escapedHTML
        } else {
            text += string
        }
    }

    func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
        text += String(decoding: CDATABlock, as: UTF8.self)
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName: String?) {
        let name = elementName.lowercased()
        if let depth = markupDepth, stack.count > depth {
            stack.removeLast()
            explicitBaseStack.removeLast()
            if !Self.voidElements.contains(name) { text += "</\(elementName)>" }
            return
        }
        let closedMarkupType: String?
        let closedHadChildren: Bool
        if markupDepth == stack.count {
            closedMarkupType = markupType
            closedHadChildren = markupHadChildren
            markupDepth = nil
            markupType = nil
            markupHadChildren = false
        } else {
            closedMarkupType = nil
            closedHadChildren = false
        }
        defer {
            stack.removeLast()
            explicitBaseStack.removeLast()
            text = ""
        }
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let parent = stack.dropLast().last ?? ""
        let grandparent = stack.dropLast(2).last ?? ""

        if var current = item {
            let direct = parent == "item" || parent == "entry"
            let isAtomPlainText = kind == .atom && !closedHadChildren && (closedMarkupType == nil || closedMarkupType == "text")
            switch name {
            case "item", "entry":
                feed.items.append(current)
                item = nil
                return
            case "title" where direct: current.title = value
            case "link" where direct && !value.isEmpty: current.link = resolveURL(value)
            case "guid", "id": if direct && !value.isEmpty { current.id = value }
            case "pubdate", "published", "dc:date", "issued":
                if direct && current.published == nil { current.published = FeedDates.parse(value) }
            case "updated", "modified", "atom:updated", "dc:modified":
                if direct { current.updated = FeedDates.parse(value) }
            case "name" where parent == "author" && (grandparent == "item" || grandparent == "entry"):
                if current.author.isEmpty { current.author = value }
            case "author" where direct && !value.isEmpty && current.author.isEmpty:
                current.author = Self.authorName(value)
            case "dc:creator" where direct:
                if current.author.isEmpty { current.author = value }
            case "description", "summary":
                if direct || current.summaryHTML.isEmpty {
                    current.summaryHTML = isAtomPlainText ? HTMLText.plainTextToHTML(value) : value
                }
            case "content:encoded", "content":
                if direct && !value.isEmpty {
                    current.contentHTML = isAtomPlainText ? HTMLText.plainTextToHTML(value) : value
                }
            case "media:description":
                if current.summaryHTML.isEmpty { current.summaryHTML = value }
            default:
                break
            }
            item = current
            return
        }

        let top = parent == "channel" || parent == "feed"
        switch name {
        case "title" where top: feed.title = value
        case "link" where top && !value.isEmpty: if feed.siteURL == nil { feed.siteURL = resolveURL(value) }
        case "description", "subtitle", "tagline":
            if top && feed.summary.isEmpty { feed.summary = value }
        case "url" where parent == "image":
            if feed.iconURL == nil { feed.iconURL = resolveURL(value) }
        case "icon", "logo":
            if top && feed.iconURL == nil { feed.iconURL = resolveURL(value) }
        case "name" where parent == "author" && (grandparent == "feed" || grandparent == "channel"):
            if feedAuthor.isEmpty { feedAuthor = value }
        case "managingeditor" where top:
            if feedAuthor.isEmpty && !value.isEmpty { feedAuthor = Self.authorName(value) }
        default:
            break
        }
    }

    // MARK: - Helpers

    private func resolveURL(_ raw: String) -> URL? {
        guard let parsed = FeedURL.parse(raw) else { return nil }
        if parsed.scheme != nil { return parsed }
        if let base = currentExplicitBase {
            return URL(string: parsed.relativeString, relativeTo: base)?.absoluteURL
        }
        return parsed
    }

    private func atomLink(_ attributes: [String: String]) {
        guard let href = attributes["href"] else { return }
        let rel = attributes["rel"] ?? "alternate"
        let type = attributes["type"]
        let parent = stack.dropLast().last
        if item != nil {
            guard parent == "item" || parent == "entry" else { return }
            switch rel {
            case "alternate":
                if item?.link == nil || type == "text/html" { item?.link = resolveURL(href) }
            case "enclosure":
                attach(href, type: type)
            default:
                break
            }
        } else if rel == "alternate", parent == "feed" || parent == "channel" {
            if feed.siteURL == nil || type == "text/html" { feed.siteURL = resolveURL(href) }
        }
    }

    private func attach(_ raw: String?, type: String?) {
        guard item != nil, let raw, let url = resolveURL(raw) else { return }
        let type = type ?? ""
        if type.hasPrefix("image/") || (type.isEmpty && Self.looksLikeImage(raw)) {
            if item?.imageURL == nil { item?.imageURL = url }
        } else if type.hasPrefix("audio/") {
            item?.audioURL = url
        }
    }

    private func setImage(_ raw: String?, preferred: Bool) {
        guard let raw, let url = resolveURL(raw) else { return }
        if item != nil {
            if preferred || item?.imageURL == nil { item?.imageURL = url }
        } else if preferred || feed.iconURL == nil {
            feed.iconURL = url
        }
    }

    private static func looksLikeImage(_ raw: String?) -> Bool {
        guard let path = raw.flatMap({ URL(string: $0) })?.path.lowercased() else { return false }
        return [".jpg", ".jpeg", ".png", ".gif", ".webp", ".avif"].contains { path.hasSuffix($0) }
    }

    /// RSS authors are often "email@example.com (Name)".
    private static func authorName(_ value: String) -> String {
        if let open = value.firstIndex(of: "("), let close = value.lastIndex(of: ")"), open < close {
            return String(value[value.index(after: open)..<close]).trimmingCharacters(in: .whitespaces)
        }
        return value
    }
}
