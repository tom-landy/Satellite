import Foundation

/// JSON Feed 1.0 and 1.1 (jsonfeed.org).
enum JSONFeed {
    static func looksLikeJSON(_ data: Data) -> Bool {
        for byte in data.prefix(64) {
            switch byte {
            case 0xEF, 0xBB, 0xBF, 0x20, 0x09, 0x0A, 0x0D: continue
            case UInt8(ascii: "{"): return true
            default: return false
            }
        }
        return false
    }

    static func parse(_ data: Data) throws -> ParsedFeed {
        guard let doc = try? JSONDecoder().decode(Document.self, from: data),
              doc.version?.contains("jsonfeed") == true else { throw FeedError.notAFeed }
        var feed = ParsedFeed()
        feed.title = doc.title?.value ?? ""
        feed.siteURL = doc.home_page_url?.value.flatMap(FeedURL.parse)
        feed.summary = doc.description?.value ?? ""
        feed.iconURL = (doc.icon?.value ?? doc.favicon?.value).flatMap(FeedURL.parse)
        let feedAuthor = doc.authors?.value?.compactMap { $0.value?.name?.value }.first
            ?? doc.author?.value?.name?.value ?? ""
        feed.items = (doc.items?.value ?? []).compactMap(\.value).map { entry in
            var item = ParsedItem()
            item.id = entry.id?.value ?? ""
            item.title = entry.title?.value ?? ""
            item.link = (entry.url?.value ?? entry.external_url?.value).flatMap(FeedURL.parse)
            item.author = entry.authors?.value?.compactMap { $0.value?.name?.value }.first
                ?? entry.author?.value?.name?.value ?? feedAuthor
            item.published = entry.date_published?.value.flatMap(FeedDates.parse)
            item.updated = entry.date_modified?.value.flatMap(FeedDates.parse)
            if let html = entry.content_html?.value, !html.isEmpty {
                item.contentHTML = html
            } else if let text = entry.content_text?.value, !text.isEmpty {
                item.contentHTML = HTMLText.plainTextToHTML(text)
            }
            if let summary = entry.summary?.value, !summary.isEmpty {
                item.summaryHTML = HTMLText.plainTextToHTML(summary)
            }
            item.imageURL = (entry.image?.value ?? entry.banner_image?.value).flatMap(FeedURL.parse)
            item.audioURL = entry.attachments?.value?.compactMap(\.value)
                .first { $0.mime_type?.value?.hasPrefix("audio/") == true && $0.url?.value != nil }
                .flatMap { $0.url?.value.flatMap(FeedURL.parse) }
            return item
        }
        return feed
    }

    // Field names match the spec, hence the snake case. Lossy wrappers prevent a single malformed
    // field or item from causing the entire feed to be rejected.
    private struct Document: Decodable {
        var version: String?
        var title: LooseString?
        var home_page_url: LossyDecodable<String>?
        var description: LooseString?
        var icon: LossyDecodable<String>?
        var favicon: LossyDecodable<String>?
        var author: LossyDecodable<Author>?
        var authors: LossyDecodable<[LossyDecodable<Author>]>?
        var items: LossyDecodable<[LossyDecodable<Item>]>?
    }

    private struct Item: Decodable {
        var id: LooseString?
        var url: LossyDecodable<String>?
        var external_url: LossyDecodable<String>?
        var title: LooseString?
        var content_html: LossyDecodable<String>?
        var content_text: LossyDecodable<String>?
        var summary: LooseString?
        var image: LossyDecodable<String>?
        var banner_image: LossyDecodable<String>?
        var date_published: LossyDecodable<String>?
        var date_modified: LossyDecodable<String>?
        var author: LossyDecodable<Author>?
        var authors: LossyDecodable<[LossyDecodable<Author>]>?
        var attachments: LossyDecodable<[LossyDecodable<Attachment>]>?
    }

    private struct Author: Decodable {
        var name: LooseString?
    }

    private struct Attachment: Decodable {
        var url: LossyDecodable<String>?
        var mime_type: LossyDecodable<String>?
    }

    /// Decodes a value if well-typed, or nil if malformed, without failing the enclosing container.
    private struct LossyDecodable<T: Decodable>: Decodable {
        var value: T?
        init(from decoder: Decoder) throws {
            let c = try decoder.singleValueContainer()
            value = try? c.decode(T.self)
        }
    }

    /// Some feeds use numbers for ids or titles; convert cleanly instead of failing the item.
    private struct LooseString: Decodable {
        var value: String
        init(from decoder: Decoder) throws {
            let c = try decoder.singleValueContainer()
            if let s = try? c.decode(String.self) {
                value = s
            } else if let i = try? c.decode(Int.self) {
                value = String(i)
            } else if let d = try? c.decode(Double.self) {
                value = String(d)
            } else {
                value = ""
            }
        }
    }
}
