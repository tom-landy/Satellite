import SafariServices
import SwiftUI
import UIKit

extension Date {
    /// "Today, 09:41", "Yesterday, 18:00", "Monday", "3 Nov".
    var articleDate: String {
        let time = formatted(date: .omitted, time: .shortened)
        if Calendar.current.isDateInToday(self) { return "Today, \(time)" }
        if Calendar.current.isDateInYesterday(self) { return "Yesterday, \(time)" }
        if self > .now.addingTimeInterval(-6 * 86400) { return formatted(.dateTime.weekday(.wide)) }
        if Calendar.current.isDate(self, equalTo: .now, toGranularity: .year) {
            return formatted(.dateTime.day().month(.abbreviated))
        }
        return formatted(.dateTime.day().month(.abbreviated).year())
    }
}

/// In-memory favicon cache so scrolling ArticleListView and SourcesView never flickers,
/// with automatic fallback to apple-touch-icon.png and favicon.ico when feeds omit an icon.
@MainActor
final class IconCache {
    static let shared = IconCache()

    private let images = NSCache<NSString, UIImage>()
    private var failed = Set<String>()
    private var inFlight: [String: Task<UIImage?, Never>] = [:]

    private init() {
        images.countLimit = 200
    }

    func cached(for key: String) -> UIImage? {
        images.object(forKey: key as NSString)
    }

    func load(key: String, candidates: [URL]) async -> UIImage? {
        if let hit = cached(for: key) { return hit }
        if failed.contains(key) || candidates.isEmpty { return nil }
        if let existing = inFlight[key] { return await existing.value }

        let task = Task<UIImage?, Never> {
            for url in candidates where url.isHTTP {
                if let image = await Self.fetchImage(url) {
                    return image
                }
            }
            return nil
        }
        inFlight[key] = task
        let image = await task.value
        inFlight[key] = nil
        if let image {
            images.setObject(image, forKey: key as NSString)
        } else {
            failed.insert(key)
        }
        return image
    }

    nonisolated private static func fetchImage(_ url: URL) async -> UIImage? {
        var request = URLRequest(url: url, cachePolicy: .returnCacheDataElseLoad, timeoutInterval: 8)
        request.setValue(FeedFetcher.userAgent, forHTTPHeaderField: "User-Agent")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              data.count <= 2 * 1024 * 1024,
              let image = UIImage(data: data),
              image.size.width >= 16 && image.size.height >= 16 else { return nil }
        return image
    }
}

/// A source's feed icon or site favicon, or its initial on a colour that's stable per host.
struct SourceIcon: View {
    let title: String
    let host: String
    let iconURL: URL?
    let siteURL: URL?
    var size: CGFloat = 28

    @State private var loaded: UIImage?

    init(source: Source?, size: CGFloat = 28) {
        self.title = source?.title ?? "?"
        self.host = source?.host ?? ""
        self.iconURL = source?.iconURL
        self.siteURL = source?.siteURL ?? source?.feedURL
        self.size = size
    }

    init(title: String, siteURL: URL, size: CGFloat = 28) {
        self.title = title
        self.host = (siteURL.host() ?? siteURL.absoluteString).replacingOccurrences(of: "www.", with: "")
        self.iconURL = nil
        self.siteURL = siteURL
        self.size = size
    }

    private var cacheKey: String { iconURL?.absoluteString ?? host }

    private var candidates: [URL] {
        var urls: [URL] = []
        if let iconURL, iconURL.isHTTP { urls.append(iconURL) }
        if let base = siteURL, let scheme = base.scheme, let rawHost = base.host, base.isHTTP {
            if let touch = URL(string: "\(scheme)://\(rawHost)/apple-touch-icon.png") { urls.append(touch) }
            if let fav = URL(string: "\(scheme)://\(rawHost)/favicon.ico") { urls.append(fav) }
        }
        return urls
    }

    private var hue: Double {
        Double(host.unicodeScalars.reduce(UInt32(7)) { $0 &* 31 &+ $1.value } % 360) / 360
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
        let image = loaded ?? IconCache.shared.cached(for: cacheKey)
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .background(Color(.secondarySystemBackground))
            } else {
                fallback
            }
        }
        .frame(width: size, height: size)
        .clipShape(shape)
        .overlay { shape.strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5) }
        .accessibilityHidden(true)
        .task(id: cacheKey) {
            guard !cacheKey.isEmpty else { return }
            if let hit = IconCache.shared.cached(for: cacheKey) {
                loaded = hit
                return
            }
            loaded = await IconCache.shared.load(key: cacheKey, candidates: candidates)
        }
    }

    private var fallback: some View {
        ZStack {
            LinearGradient(colors: [Color(hue: hue, saturation: 0.45, brightness: 0.55),
                                    Color(hue: hue, saturation: 0.6, brightness: 0.3)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Text(String(title.prefix(1)).uppercased())
                .font(.system(size: size * 0.5, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.85))
        }
    }
}

/// Safari inside the app, for opening an article's web page.
struct SafariView: UIViewControllerRepresentable {
    let url: URL
    @Environment(\.theme) private var theme

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let controller = SFSafariViewController(url: url)
        controller.preferredControlTintColor = UIColor(theme.color)
        return controller
    }

    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}

struct IdentifiedURL: Identifiable, Equatable {
    let url: URL
    var id: String { url.absoluteString }
}
