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

    static func candidateURLs(iconURL: URL?, siteURL: URL?) -> [URL] {
        var urls: [URL] = []
        if let iconURL, iconURL.isHTTP { urls.append(iconURL) }
        if let base = siteURL, let scheme = base.scheme, let rawHost = base.host, base.isHTTP {
            for path in ["apple-touch-icon.png", "apple-touch-icon-precomposed.png", "favicon.ico"] {
                if let url = URL(string: "\(scheme)://\(rawHost)/\(path)") { urls.append(url) }
            }
        }
        return urls
    }

    static func hue(for host: String) -> Double {
        Double(host.unicodeScalars.reduce(UInt32(7)) { $0 &* 31 &+ $1.value } % 360) / 360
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

/// Large square source artwork for the Orbit-style Library grid. High-res icons fill the tile;
/// small favicons sit crisply centered on a colour-matched gradient so they never look blurry.
struct SourceArtwork: View {
    let source: Source
    let unreadCount: Int
    @Environment(\.theme) private var theme
    @State private var loaded: UIImage?

    private var cacheKey: String { source.iconURL?.absoluteString ?? source.host }
    private var candidates: [URL] {
        IconCache.candidateURLs(iconURL: source.iconURL, siteURL: source.siteURL ?? source.feedURL)
    }
    private var hue: Double { IconCache.hue(for: source.host) }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        let image = loaded ?? IconCache.shared.cached(for: cacheKey)
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                ZStack {
                    gradientBackground
                    if let image {
                        if min(image.size.width, image.size.height) >= 96 {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFill()
                                .background(Color(.secondarySystemBackground))
                        } else {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 52, height: 52)
                                .padding(14)
                                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .shadow(color: .black.opacity(0.18), radius: 8, y: 3)
                        }
                    } else {
                        Text(String(source.title.prefix(1)).uppercased())
                            .font(.system(size: 56, weight: .bold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.9))
                    }
                }
            }
            .clipShape(shape)
        .overlay(alignment: .topTrailing) {
            if unreadCount > 0 {
                Text("\(unreadCount)")
                    .font(.caption2.weight(.bold).monospacedDigit())
                    .foregroundStyle(AccentTheme.onColor)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(theme.color, in: Capsule())
                    .shadow(color: .black.opacity(0.2), radius: 4, y: 1)
                    .padding(8)
            }
        }
        .overlay(alignment: .topLeading) {
            if source.lastError != nil {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.orange)
                    .padding(6)
                    .background(.ultraThinMaterial, in: Circle())
                    .padding(8)
            }
        }
        .overlay { shape.strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5) }
        .shadow(color: .black.opacity(0.07), radius: 6, y: 2)
        .task(id: cacheKey) {
            guard !cacheKey.isEmpty else { return }
            if let hit = IconCache.shared.cached(for: cacheKey) {
                loaded = hit
                return
            }
            loaded = await IconCache.shared.load(key: cacheKey, candidates: candidates)
        }
    }

    private var gradientBackground: some View {
        LinearGradient(colors: [Color(hue: hue, saturation: 0.45, brightness: 0.55),
                                Color(hue: hue, saturation: 0.62, brightness: 0.28)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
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
        IconCache.candidateURLs(iconURL: iconURL, siteURL: siteURL)
    }

    private var hue: Double { IconCache.hue(for: host) }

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
