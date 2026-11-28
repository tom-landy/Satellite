import Foundation

extension String {
    /// Visible text of an HTML fragment: tags removed, entities decoded, paragraphs kept as line breaks.
    var htmlPlainText: String {
        guard contains("<") || contains("&") else {
            return trimmingCharacters(in: .whitespacesAndNewlines)
        }
        var s = HTMLText.replace(HTMLText.scriptStylePattern, in: self, with: "")
        s = HTMLText.replace(HTMLText.commentPattern, in: s, with: "")
        s = HTMLText.replace(HTMLText.blockBreakPattern, in: s, with: "\n")
        s = HTMLText.replace(HTMLText.htmlTagPattern, in: s, with: "")
        s = s.decodingHTMLEntities
        s = HTMLText.replace(HTMLText.spacesPattern, in: s, with: " ")
        s = HTMLText.replace(HTMLText.lineSpacesPattern, in: s, with: "\n")
        return HTMLText.replace(HTMLText.extraNewlinesPattern, in: s, with: "\n\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Plain text squashed onto one line, for titles and labels that may contain inline HTML.
    /// Only strips recognised HTML tags so titles like "Array<Int>" or "x < y and y > z" stay intact.
    var htmlInlineText: String {
        var s = self
        if s.contains("<") {
            s = HTMLText.replace(HTMLText.commentPattern, in: s, with: "")
            s = HTMLText.replace(HTMLText.knownHTMLTagPattern, in: s, with: "")
        }
        s = s.decodingHTMLEntities
        return HTMLText.replace(HTMLText.whitespacePattern, in: s, with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Escapes text for use inside HTML, including attribute values.
    var escapedHTML: String {
        var s = replacingOccurrences(of: "&", with: "&amp;")
        s = s.replacingOccurrences(of: "<", with: "&lt;")
        s = s.replacingOccurrences(of: ">", with: "&gt;")
        return s.replacingOccurrences(of: "\"", with: "&quot;")
    }

    var decodingHTMLEntities: String {
        guard contains("&") else { return self }
        let ns = self as NSString
        let matches = HTMLText.entityPattern.matches(in: self, range: NSRange(location: 0, length: ns.length))
        guard !matches.isEmpty else { return self }
        var out = ""
        var last = 0
        for m in matches {
            out += ns.substring(with: NSRange(location: last, length: m.range.location - last))
            let body = ns.substring(with: m.range(at: 1))
            if let decoded = HTMLText.decodeEntity(body) {
                out += decoded
            } else {
                out += ns.substring(with: m.range)
            }
            last = m.range.location + m.range.length
        }
        out += ns.substring(from: last)
        return out
    }
}

enum HTMLText {
    static let entityPattern = try! NSRegularExpression(pattern: "&(#[0-9]{1,7}|#[xX][0-9a-fA-F]{1,6}|[a-zA-Z][a-zA-Z0-9]{1,31});")
    static let scriptStylePattern = try! NSRegularExpression(pattern: "<(script|style)\\b[^>]*>[\\s\\S]*?</\\1>", options: .caseInsensitive)
    static let commentPattern = try! NSRegularExpression(pattern: "<!--[\\s\\S]*?-->")
    static let blockBreakPattern = try! NSRegularExpression(pattern: "<br\\s*/?>|</(p|div|li|h[1-6]|blockquote|tr|figure)>", options: .caseInsensitive)
    static let htmlTagPattern = try! NSRegularExpression(pattern: "</?[a-zA-Z][a-zA-Z0-9:-]*(?:\\s[^<>]*?)?/?>")
    static let knownHTMLTagPattern = try! NSRegularExpression(
        pattern: "</?(?:a|abbr|b|bdi|bdo|br|cite|code|del|dfn|div|em|font|h[1-6]|i|img|ins|kbd|mark|p|q|s|samp|small|span|strike|strong|sub|sup|time|u|var|wbr)(?:\\s[^<>]*?)?/?>",
        options: .caseInsensitive)
    static let spacesPattern = try! NSRegularExpression(pattern: "[ \\t\\u00A0]+")
    static let lineSpacesPattern = try! NSRegularExpression(pattern: " *\\n *")
    static let extraNewlinesPattern = try! NSRegularExpression(pattern: "\\n{3,}")
    static let whitespacePattern = try! NSRegularExpression(pattern: "\\s+")
    private static let imagePattern = try! NSRegularExpression(pattern: "<img\\b[^>]*>", options: .caseInsensitive)
    private static let pixelPattern = try! NSRegularExpression(pattern: "\\b(?:width|height)\\s*=\\s*[\"']?[01][\"'\\s/>]", options: .caseInsensitive)
    private static let srcPattern = try! NSRegularExpression(pattern: "\\ssrc\\s*=\\s*(?:\"([^\"]*)\"|'([^']*)'|([^\\s\"'>]+))", options: .caseInsensitive)

    static func replace(_ regex: NSRegularExpression, in string: String, with template: String) -> String {
        let range = NSRange(location: 0, length: (string as NSString).length)
        return regex.stringByReplacingMatches(in: string, range: range, withTemplate: template)
    }

    /// Converts plain text (Atom `type="text"`, JSON Feed `content_text`/`summary`) into safe HTML paragraphs.
    static func plainTextToHTML(_ text: String) -> String {
        let normalised = text.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalised.isEmpty else { return "" }
        return normalised.escapedHTML
            .components(separatedBy: "\n\n")
            .map { "<p>" + $0.replacingOccurrences(of: "\n", with: "<br>") + "</p>" }
            .joined()
    }

    private static let named: [String: String] = [
        "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": "\u{00A0}",
        "ndash": "–", "mdash": "—", "lsquo": "‘", "rsquo": "’", "sbquo": "‚", "ldquo": "“", "rdquo": "”",
        "bdquo": "„", "hellip": "…", "bull": "•", "middot": "·", "copy": "©", "reg": "®", "trade": "™",
        "deg": "°", "plusmn": "±", "times": "×", "divide": "÷", "frac12": "½", "frac14": "¼", "frac34": "¾",
        "euro": "€", "pound": "£", "yen": "¥", "cent": "¢", "sect": "§", "para": "¶", "laquo": "«", "raquo": "»",
        "lsaquo": "‹", "rsaquo": "›", "prime": "′", "Prime": "″", "larr": "←", "rarr": "→", "uarr": "↑", "darr": "↓",
        "thinsp": "\u{2009}", "ensp": "\u{2002}", "emsp": "\u{2003}", "zwnj": "\u{200C}", "zwj": "\u{200D}", "shy": "\u{00AD}",
        "aacute": "á", "eacute": "é", "iacute": "í", "oacute": "ó", "uacute": "ú", "Aacute": "Á", "Eacute": "É",
        "agrave": "à", "egrave": "è", "igrave": "ì", "ograve": "ò", "ugrave": "ù", "acirc": "â", "ecirc": "ê",
        "icirc": "î", "ocirc": "ô", "ucirc": "û", "auml": "ä", "euml": "ë", "iuml": "ï", "ouml": "ö", "uuml": "ü",
        "Auml": "Ä", "Ouml": "Ö", "Uuml": "Ü", "szlig": "ß", "ccedil": "ç", "Ccedil": "Ç", "ntilde": "ñ",
        "Ntilde": "Ñ", "aring": "å", "Aring": "Å", "aelig": "æ", "oslash": "ø", "Oslash": "Ø", "iexcl": "¡", "iquest": "¿",
    ]

    static func decodeEntity(_ body: String) -> String? {
        if body.hasPrefix("#") {
            let digits = body.dropFirst()
            let value: UInt32?
            if digits.first == "x" || digits.first == "X" {
                value = UInt32(digits.dropFirst(), radix: 16)
            } else {
                value = UInt32(digits)
            }
            guard let value, let scalar = Unicode.Scalar(value) else { return nil }
            return String(Character(scalar))
        }
        return named[body]
    }

    /// A short plain-text preview of an article.
    static func excerpt(fromPlainText text: String, limit: Int = 280) -> String {
        let flat = replace(whitespacePattern, in: text, with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        guard flat.count > limit else { return flat }
        let cut = flat.prefix(limit)
        if let space = cut.lastIndex(of: " ") {
            return String(cut[..<space]) + "…"
        }
        return String(cut) + "…"
    }

    static func wordCount(_ text: String) -> Int {
        text.split(whereSeparator: { $0.isWhitespace }).count
    }

    /// The first real image in some HTML, skipping tracking pixels and inline data.
    static func firstImage(in html: String, base: URL?) -> URL? {
        let ns = html as NSString
        for tag in imagePattern.matches(in: html, range: NSRange(location: 0, length: ns.length)) {
            let element = ns.substring(with: tag.range)
            let el = element as NSString
            let elRange = NSRange(location: 0, length: el.length)
            if pixelPattern.firstMatch(in: element, range: elRange) != nil { continue }
            guard let src = srcPattern.firstMatch(in: element, range: elRange) else { continue }
            var rawValue = ""
            for group in 1...3 where src.range(at: group).location != NSNotFound {
                rawValue = el.substring(with: src.range(at: group))
                break
            }
            let value = rawValue.decodingHTMLEntities.trimmingCharacters(in: .whitespaces)
            if value.isEmpty || value.hasPrefix("data:") { continue }
            if let url = URL(string: value, relativeTo: base)?.absoluteURL, url.isHTTP {
                return url
            }
        }
        return nil
    }
}
