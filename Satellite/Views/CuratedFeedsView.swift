import SwiftData
import SwiftUI

struct CuratedFeed: Identifiable, Hashable {
    let title: String
    let summary: String
    let url: URL
    let siteURL: URL
    var id: URL { url }

    init(_ title: String, _ summary: String, feed: String, site: String) {
        self.title = title
        self.summary = summary
        self.url = URL(string: feed)!
        self.siteURL = URL(string: site)!
    }
}

struct CuratedCategory: Identifiable {
    let name: String
    let symbol: String
    let feeds: [CuratedFeed]
    var id: String { name }

    static let all: [CuratedCategory] = [
        CuratedCategory(name: "News", symbol: "newspaper", feeds: [
            CuratedFeed("BBC News", "UK and world headlines",
                        feed: "https://feeds.bbci.co.uk/news/rss.xml", site: "https://www.bbc.co.uk/news"),
            CuratedFeed("The Guardian", "News, features and opinion",
                        feed: "https://www.theguardian.com/uk/rss", site: "https://www.theguardian.com"),
            CuratedFeed("NPR News", "World and US reporting",
                        feed: "https://feeds.npr.org/1001/rss.xml", site: "https://www.npr.org"),
        ]),
        CuratedCategory(name: "Tech & Apple", symbol: "laptopcomputer", feeds: [
            CuratedFeed("Daring Fireball", "John Gruber on Apple and the web",
                        feed: "https://daringfireball.net/feeds/main", site: "https://daringfireball.net"),
            CuratedFeed("Six Colors", "Apple news, reviews and analysis",
                        feed: "https://sixcolors.com/feed/", site: "https://sixcolors.com"),
            CuratedFeed("512 Pixels", "Stephen Hackett on Apple, Macs and history",
                        feed: "https://feedpress.me/512pixels", site: "https://512pixels.net"),
            CuratedFeed("MacStories", "In-depth Apple news, apps and workflows",
                        feed: "https://www.macstories.net/feed/", site: "https://www.macstories.net"),
            CuratedFeed("The Enthusiast", "Myke Hurley on tech, creativity and podcasts",
                        feed: "https://www.theenthusiast.net/rss/", site: "https://www.theenthusiast.net"),
            CuratedFeed("The Verge", "Consumer tech, science and gadgets",
                        feed: "https://www.theverge.com/rss/index.xml", site: "https://www.theverge.com"),
            CuratedFeed("Ars Technica", "Deep-dive tech journalism",
                        feed: "https://feeds.arstechnica.com/arstechnica/index", site: "https://arstechnica.com"),
            CuratedFeed("Platformer", "Silicon Valley and tech platforms",
                        feed: "https://www.platformer.news/rss/", site: "https://www.platformer.news"),
        ]),
        CuratedCategory(name: "Developers", symbol: "chevron.left.forwardslash.chevron.right", feeds: [
            CuratedFeed("Hacker News", "Front page links and discussions",
                        feed: "https://hnrss.org/frontpage", site: "https://news.ycombinator.com"),
            CuratedFeed("Swift.org Blog", "Official Swift language news",
                        feed: "https://www.swift.org/atom.xml", site: "https://www.swift.org/blog/"),
            CuratedFeed("Simon Willison", "AI, Python and open-source tools",
                        feed: "https://simonwillison.net/atom/everything/", site: "https://simonwillison.net"),
            CuratedFeed("Slashdot", "News for nerds, stuff that matters",
                        feed: "https://rss.slashdot.org/Slashdot/slashdotMain", site: "https://slashdot.org"),
        ]),
        CuratedCategory(name: "Science & Ideas", symbol: "sparkles", feeds: [
            CuratedFeed("Kottke", "Long-running blog of interesting links",
                        feed: "https://feeds.kottke.org/main", site: "https://kottke.org"),
            CuratedFeed("Quanta Magazine", "Illuminating math, physics and biology",
                        feed: "https://api.quantamagazine.org/feed/", site: "https://www.quantamagazine.org"),
            CuratedFeed("Aeon", "Essays on philosophy, science and ideas",
                        feed: "https://aeon.co/feed.rss", site: "https://aeon.co"),
        ]),
        CuratedCategory(name: "Comics & Fun", symbol: "face.smiling", feeds: [
            CuratedFeed("xkcd", "Romance, sarcasm, math and language",
                        feed: "https://xkcd.com/atom.xml", site: "https://xkcd.com"),
            CuratedFeed("What If?", "Absurd hypothetical questions, answered",
                        feed: "https://what-if.xkcd.com/feed.atom", site: "https://what-if.xkcd.com"),
        ]),
    ]
}

/// Curated starter feeds across News, Tech, Developers, Science and Comics — one tap to follow.
struct CuratedFeedsView: View {
    var inSheet = false
    @Environment(ReadingQueue.self) private var queue
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    @Query private var sources: [Source]
    @State private var adding: Set<URL> = []
    @State private var searchText = ""
    @State private var errorMessage: String?

    private var filteredCategories: [CuratedCategory] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return CuratedCategory.all }
        return CuratedCategory.all.compactMap { category in
            let matches = category.feeds.filter {
                $0.title.localizedCaseInsensitiveContains(query)
                    || $0.summary.localizedCaseInsensitiveContains(query)
                    || category.name.localizedCaseInsensitiveContains(query)
            }
            return matches.isEmpty ? nil : CuratedCategory(name: category.name, symbol: category.symbol, feeds: matches)
        }
    }

    var body: some View {
        if inSheet {
            NavigationStack {
                content
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { dismiss() }
                        }
                    }
            }
        } else {
            content
        }
    }

    private var content: some View {
        Group {
            if filteredCategories.isEmpty {
                ContentUnavailableView.search(text: searchText)
            } else {
                List {
                    ForEach(filteredCategories) { category in
                        Section {
                            ForEach(category.feeds) { feed in
                                row(for: feed)
                            }
                        } header: {
                            Label(category.name, systemImage: category.symbol)
                        }
                    }
                }
            }
        }
        .navigationTitle("Browse Feeds")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: "Search news, tech, blogs…")
        .sensoryFeedback(.success, trigger: sources.count)
        .alert(errorMessage ?? "", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }

    private func row(for feed: CuratedFeed) -> some View {
        let followed = isFollowed(feed)
        let isAdding = adding.contains(feed.url)
        return Button {
            add(feed)
        } label: {
            HStack(spacing: 12) {
                SourceIcon(title: feed.title, siteURL: feed.siteURL, size: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text(feed.title)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(feed.summary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                if isAdding {
                    ProgressView()
                } else if followed {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(theme.color)
                } else {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                        .foregroundStyle(theme.color)
                }
            }
        }
        .disabled(followed || isAdding)
        .accessibilityLabel(followed ? "\(feed.title), following" : "Follow \(feed.title)")
    }

    private func isFollowed(_ feed: CuratedFeed) -> Bool {
        let targetHost = feed.url.host()?.lowercased()
        let targetPath = feed.url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        return sources.contains { source in
            if source.feedURL == feed.url { return true }
            let host = source.feedURL.host()?.lowercased()
            let path = source.feedURL.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            return host == targetHost && path == targetPath
        }
    }

    private func add(_ feed: CuratedFeed) {
        guard !adding.contains(feed.url), !isFollowed(feed) else { return }
        adding.insert(feed.url)
        Task {
            defer { adding.remove(feed.url) }
            do {
                try await FeedService.add(feed.url, context: context)
                if queue.entries.allSatisfy({ $0.article.readAt == nil }) {
                    queue.rebuild(context, keepPlace: false, markCurrent: false)
                } else {
                    queue.addNew(context, markIfAtEnd: false)
                }
            } catch {
                errorMessage = "Couldn't add \(feed.title): \(error.localizedDescription)"
            }
        }
    }
}
