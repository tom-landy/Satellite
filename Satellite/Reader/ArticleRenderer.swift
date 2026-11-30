import Foundation
import SwiftUI

enum Typeface: String, CaseIterable, Identifiable {
    case system, serif

    static let storageKey = "readerTypeface"
    var id: String { rawValue }
    var name: String { self == .system ? "San Francisco" : "New York" }
    var cssFamily: String { self == .system ? "-apple-system, system-ui, sans-serif" : "ui-serif, 'New York', Georgia, serif" }
    var design: Font.Design { self == .system ? .default : .serif }
}

/// How articles look. Changes redraw the visible pages.
struct ReaderStyle: Equatable {
    static let scaleKey = "readerTextScale"
    static let scales: [Double] = [0.85, 0.92, 1.0, 1.08, 1.16, 1.25, 1.35, 1.5]

    var typeface: Typeface = .system
    /// Multiplies the Dynamic Type body size.
    var textScale: Double = 1.0
    var theme: AccentTheme = .standard
}

/// Turns an article into the page the reader shows: title, byline, then the article
/// in a clean single column. Page scripts never run (see ArticlePageController).
@MainActor
enum ArticleRenderer {
    /// Links with this scheme are buttons inside the page, handled by the app.
    static let actionScheme = "satellite-action"

    static func imageActionHref(for url: URL) -> String? {
        guard url.isHTTP,
              let encoded = url.absoluteString.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else { return nil }
        return "\(actionScheme):image?\(encoded)"
    }

    static func imageURL(fromAction url: URL) -> URL? {
        guard url.scheme == actionScheme else { return nil }
        let prefix = "\(actionScheme):image?"
        guard url.absoluteString.hasPrefix(prefix) else { return nil }
        let encoded = String(url.absoluteString.dropFirst(prefix.count))
        guard let raw = encoded.removingPercentEncoding, let target = URL(string: raw), target.isHTTP else { return nil }
        return target
    }

    static func html(for article: Article, style: ReaderStyle) -> String {
        let body = clean(article.bodyHTML, baseURL: article.link)
        var meta: [String] = []
        if !article.author.isEmpty { meta.append(article.author.escapedHTML) }
        meta.append(article.date.articleDate.escapedHTML)
        if article.displayWordCount >= 120 || article.showsFullText { meta.append("\(article.readingMinutes) min read") }

        var hero = ""
        if let image = article.imageURL, image.isHTTP, !bodyContainsImage(body, image: image) {
            let img = "<img src=\"\(image.absoluteString.escapedHTML)\" alt=\"\">"
            if let href = imageActionHref(for: image) {
                hero = "<figure class=\"hero\"><a class=\"img-zoom\" href=\"\(href.escapedHTML)\">\(img)</a></figure>"
            } else {
                hero = "<figure class=\"hero\">\(img)</figure>"
            }
        }

        var notes = ""
        if article.showsFullText {
            notes = "<p class=\"note\">Full article from the website · <a href=\"\(actionScheme):fulltext\">Show the feed's version</a></p>"
        }

        var footer = ""
        if article.isTeaser && !article.showsFullText && article.link?.isHTTP == true {
            footer += "<a class=\"button primary\" href=\"\(actionScheme):fulltext\">Load the Full Article</a>"
        }
        if let audio = article.audioURL, audio.isHTTP {
            footer += "<a class=\"button\" href=\"\(audio.absoluteString.escapedHTML)\">Play the Audio</a>"
        }
        if let link = article.link, link.isHTTP {
            footer += "<a class=\"button\" href=\"\(link.absoluteString.escapedHTML)\">Open \((link.host() ?? "Website").replacingOccurrences(of: "www.", with: "").escapedHTML)</a>"
        }

        let titleHTML: String
        if let link = article.link, link.isHTTP {
            titleHTML = "<a href=\"\(link.absoluteString.escapedHTML)\">\(article.title.escapedHTML)</a>"
        } else {
            titleHTML = article.title.escapedHTML
        }

        return """
        <!doctype html>
        <html><head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
        <meta http-equiv="Content-Security-Policy" content="script-src 'none'; object-src 'none'; frame-src 'none'">
        <style>\(css(style))</style>
        </head><body>
        <header>
          <h1>\(titleHTML)</h1>
          <div class="meta">\(meta.joined(separator: " · "))</div>
        </header>
        \(notes)
        \(hero)
        <article>\(body)</article>
        <footer>\(footer)</footer>
        </body></html>
        """
    }

    private static let iframePattern = try! NSRegularExpression(
        pattern: "<iframe\\b[^>]*>[\\s\\S]*?</iframe>|<iframe\\b[^>]*>", options: .caseInsensitive)
    private static let iframeSrcPattern = try! NSRegularExpression(
        pattern: "\\ssrc\\s*=\\s*(?:\"([^\"]*)\"|'([^']*)'|([^\\s\"'>]+))", options: .caseInsensitive)
    private static let youtubeEmbedPattern = try! NSRegularExpression(
        pattern: "(?:youtube\\.com|youtube-nocookie\\.com)/embed/([A-Za-z0-9_-]{11})", options: .caseInsensitive)
    private static let vimeoEmbedPattern = try! NSRegularExpression(
        pattern: "player\\.vimeo\\.com/video/([0-9]+)", options: .caseInsensitive)

    private static let stripPatterns: [NSRegularExpression] = [
        "<script\\b[\\s\\S]*?</script>",
        "<style\\b[\\s\\S]*?</style>",
        "<iframe\\b[\\s\\S]*?</iframe>",
        "<iframe\\b[^>]*>",
        "<base\\b[^>]*>",
        "<link\\b[^>]*>",
        "<meta\\b[^>]*>",
        "<form\\b[\\s\\S]*?</form>",
        "\\son[a-z]+\\s*=\\s*(?:\"[^\"]*\"|'[^']*'|[^\\s>]+)",
    ].map { try! NSRegularExpression(pattern: $0, options: .caseInsensitive) }

    private static let imgTagPattern = try! NSRegularExpression(pattern: "<img\\b[^>]*>", options: .caseInsensitive)
    private static let anchorOrImgPattern = try! NSRegularExpression(
        pattern: "<a\\b[^>]*>|</a>|<img\\b[^>]*>", options: .caseInsensitive)
    private static let pixelImgPattern = try! NSRegularExpression(
        pattern: "\\b(?:width|height)\\s*=\\s*[\"']?[01][\"'\\s/>]", options: .caseInsensitive)
    private static let dataSrcPattern = try! NSRegularExpression(pattern: "\\s(?:data-src|data-lazy-src)\\s*=", options: .caseInsensitive)
    private static let existingSrcPattern = try! NSRegularExpression(
        pattern: "\\ssrc\\s*=\\s*(?:\"[^\"]*\"|'[^']*'|[^\\s>]+)", options: .caseInsensitive)

    private static let genericImageNames: Set<String> = [
        "", "/", "image", "img", "photo", "picture", "resize", "thumb", "thumbnail",
        "default", "cover", "hero", "banner", "index.jpg", "index.png", "image.jpg", "image.png",
    ]

    private static func bodyContainsImage(_ body: String, image: URL) -> Bool {
        if body.contains(image.absoluteString) { return true }
        let name = image.lastPathComponent
        guard name.count >= 6, !genericImageNames.contains(name.lowercased()) else { return false }
        return body.contains(name)
    }

    /// Replaces YouTube and Vimeo iframes with clickable cards before remaining iframes are stripped.
    private static func replaceVideoEmbeds(in html: String) -> String {
        let ns = html as NSString
        let matches = iframePattern.matches(in: html, range: NSRange(location: 0, length: ns.length))
        guard !matches.isEmpty else { return html }
        var out = ""
        var last = 0
        for match in matches {
            out += ns.substring(with: NSRange(location: last, length: match.range.location - last))
            let tag = ns.substring(with: match.range)
            if let card = videoCard(forIframe: tag) {
                out += card
            }
            last = match.range.location + match.range.length
        }
        out += ns.substring(from: last)
        return out
    }

    private static func videoCard(forIframe tag: String) -> String? {
        let ns = tag as NSString
        let range = NSRange(location: 0, length: ns.length)
        guard let srcMatch = iframeSrcPattern.firstMatch(in: tag, range: range) else { return nil }
        var src = ""
        for group in 1...3 where srcMatch.range(at: group).location != NSNotFound {
            src = ns.substring(with: srcMatch.range(at: group)).decodingHTMLEntities
            break
        }
        guard !src.isEmpty else { return nil }
        let srcNS = src as NSString
        let srcRange = NSRange(location: 0, length: srcNS.length)
        if let yt = youtubeEmbedPattern.firstMatch(in: src, range: srcRange) {
            let id = srcNS.substring(with: yt.range(at: 1))
            let watchURL = "https://www.youtube.com/watch?v=\(id)"
            let thumbURL = "https://i.ytimg.com/vi/\(id)/hqdefault.jpg"
            return """
            <figure class="video-card"><a href="\(watchURL)"><img src="\(thumbURL)" alt="YouTube video"><span>Watch on YouTube ↗</span></a></figure>
            """
        }
        if let vimeo = vimeoEmbedPattern.firstMatch(in: src, range: srcRange) {
            let id = srcNS.substring(with: vimeo.range(at: 1))
            let watchURL = "https://vimeo.com/\(id)"
            return "<p><a class=\"button\" href=\"\(watchURL)\">Watch on Vimeo ↗</a></p>"
        }
        return nil
    }

    /// Strips what never belongs in a reading view, promotes lazy-loaded images, and wraps
    /// standalone images in zoomable links (keeping JS disabled).
    private static func clean(_ html: String, baseURL: URL?) -> String {
        var s = replaceVideoEmbeds(in: html)
        for regex in stripPatterns {
            s = HTMLText.replace(regex, in: s, with: "")
        }
        // Lazy-loading images often keep a placeholder in src="..." and the real URL in data-src="...".
        // Strip the placeholder src first so HTML parsers don't ignore the promoted attribute.
        let ns = s as NSString
        let matches = imgTagPattern.matches(in: s, range: NSRange(location: 0, length: ns.length))
        if !matches.isEmpty {
            var out = ""
            var last = 0
            for match in matches {
                out += ns.substring(with: NSRange(location: last, length: match.range.location - last))
                var tag = ns.substring(with: match.range)
                let tagRange = NSRange(location: 0, length: (tag as NSString).length)
                if dataSrcPattern.firstMatch(in: tag, range: tagRange) != nil {
                    tag = HTMLText.replace(existingSrcPattern, in: tag, with: "")
                    tag = HTMLText.replace(dataSrcPattern, in: tag, with: " src=")
                }
                out += tag
                last = match.range.location + match.range.length
            }
            out += ns.substring(from: last)
            s = out
        }
        return wrapZoomableImages(in: s, baseURL: baseURL)
    }

    private static func wrapZoomableImages(in html: String, baseURL: URL?) -> String {
        let ns = html as NSString
        let matches = anchorOrImgPattern.matches(in: html, range: NSRange(location: 0, length: ns.length))
        guard !matches.isEmpty else { return html }
        var out = ""
        var last = 0
        var linkDepth = 0
        for match in matches {
            out += ns.substring(with: NSRange(location: last, length: match.range.location - last))
            let token = ns.substring(with: match.range)
            let lower = token.lowercased()
            if lower.hasPrefix("</a") {
                linkDepth = max(0, linkDepth - 1)
                out += token
            } else if lower.hasPrefix("<a") {
                linkDepth += 1
                out += token
            } else if linkDepth == 0,
                      let resolved = zoomableImageURL(in: token, baseURL: baseURL),
                      let href = imageActionHref(for: resolved) {
                out += "<a class=\"img-zoom\" href=\"\(href.escapedHTML)\">\(token)</a>"
            } else {
                out += token
            }
            last = match.range.location + match.range.length
        }
        out += ns.substring(from: last)
        return out
    }

    private static func zoomableImageURL(in imgTag: String, baseURL: URL?) -> URL? {
        let ns = imgTag as NSString
        let range = NSRange(location: 0, length: ns.length)
        if pixelImgPattern.firstMatch(in: imgTag, range: range) != nil { return nil }
        guard let srcMatch = iframeSrcPattern.firstMatch(in: imgTag, range: range) else { return nil }
        var raw = ""
        for group in 1...3 where srcMatch.range(at: group).location != NSNotFound {
            raw = ns.substring(with: srcMatch.range(at: group)).decodingHTMLEntities
                .trimmingCharacters(in: .whitespacesAndNewlines)
            break
        }
        guard !raw.isEmpty, !raw.hasPrefix("data:"),
              let resolved = URL(string: raw, relativeTo: baseURL)?.absoluteURL,
              resolved.isHTTP else { return nil }
        return resolved
    }

    private static func hex(_ value: UInt32) -> String { String(format: "#%06X", value) }

    private static func css(_ style: ReaderStyle) -> String {
        // The same light and dark accent shades as the rest of the app (AccentTheme.color).
        let accent = style.theme.hexValues.base
        let lightAccent = hex(style.theme.lightHex)
        let percent = Int((style.textScale * 100).rounded())
        return """
        :root { color-scheme: light dark; --accent: \(lightAccent); --text: #1C1C1E; --secondary: #6C6C70;
                --rule: rgba(60,60,67,0.18); --code: rgba(118,118,128,0.12); }
        @media (prefers-color-scheme: dark) {
          :root { --accent: \(hex(accent)); --text: #E8E8ED; --secondary: #98989F; --rule: rgba(84,84,88,0.6); --code: rgba(118,118,128,0.24); }
        }
        html { font: -apple-system-body; -webkit-text-size-adjust: none; }
        body { font-family: \(style.typeface.cssFamily); font-size: \(percent)%; line-height: 1.6; color: var(--text);
               background: transparent; margin: 0 auto; max-width: 42em;
               padding: 20px max(22px, env(safe-area-inset-right)) 48px max(22px, env(safe-area-inset-left));
               overflow-wrap: break-word; word-wrap: break-word; -webkit-hyphens: auto; hyphens: auto; }
        header { margin-bottom: 1.4em; }
        h1 { font-size: 1.6em; line-height: 1.2; margin: 0 0 0.4em; font-weight: 700; -webkit-hyphens: manual; hyphens: manual; }
        h1 a { color: inherit; text-decoration: none; }
        .meta, .note { font: -apple-system-subheadline; font-family: -apple-system, system-ui; color: var(--secondary); }
        .note { margin: -0.6em 0 1.4em; }
        a { color: var(--accent); text-decoration-thickness: 1px; text-underline-offset: 2px; }
        article { font-size: 1em; }
        article > :first-child { margin-top: 0; }
        h2, h3, h4 { line-height: 1.3; margin: 1.6em 0 0.5em; }
        h2 { font-size: 1.25em; } h3 { font-size: 1.1em; } h4 { font-size: 1em; }
        p, ul, ol, figure, blockquote, pre, table { margin: 0 0 1em; }
        img, video, iframe, svg, picture { max-width: 100% !important; height: auto !important; border-radius: 8px; }
        img[width="1"], img[height="1"] { display: none; }
        figure { margin-left: 0; margin-right: 0; }
        figure.hero { margin: 0 0 1.4em; }
        figure.hero img { width: 100%; }
        a.img-zoom { text-decoration: none; }
        figure.video-card { margin: 0 0 1.2em; border-radius: 12px; overflow: hidden; background: var(--code); }
        figure.video-card a { display: block; text-decoration: none; }
        figure.video-card img { display: block; width: 100%; border-radius: 0; }
        figure.video-card span { display: block; padding: 10px 14px; font: -apple-system-subheadline; font-family: -apple-system, system-ui; font-weight: 600; color: var(--accent); }
        figcaption { font: -apple-system-footnote; color: var(--secondary); margin-top: 0.4em; }
        blockquote { margin-left: 0; padding-left: 1em; border-left: 3px solid var(--accent); color: var(--secondary); }
        pre, code { font-family: ui-monospace, Menlo, monospace; font-size: 0.85em; background: var(--code); border-radius: 6px; }
        code { padding: 0.1em 0.3em; }
        pre { padding: 0.8em 1em; white-space: pre-wrap; }
        pre code { background: none; padding: 0; font-size: 1em; }
        table { display: block; overflow-x: auto; border-collapse: collapse; font-size: 0.9em; }
        td, th { border: 1px solid var(--rule); padding: 0.3em 0.6em; }
        hr { border: none; border-top: 1px solid var(--rule); margin: 2em 0; }
        footer { margin-top: 2.4em; padding-top: 1.4em; border-top: 1px solid var(--rule); display: flex; flex-direction: column; gap: 10px; }
        footer:empty { display: none; }
        .button { display: block; text-align: center; font: -apple-system-headline; font-family: -apple-system, system-ui;
                  padding: 13px; border-radius: 12px; text-decoration: none; background: var(--code); color: var(--accent); }
        .button.primary { background: var(--accent); color: white; }
        @media (prefers-color-scheme: dark) { .button.primary { color: black; } }
        """
    }
}
