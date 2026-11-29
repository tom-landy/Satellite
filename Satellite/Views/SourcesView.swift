import SwiftData
import SwiftUI

private enum SourcesLayout: String {
    case grid, list
}

/// Everything you follow, plus Saved and Browse Feeds — Orbit's 2-column artwork grid by default,
/// with a one-tap toggle to compact list view.
struct SourcesView: View {
    @Environment(ReadingQueue.self) private var queue
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.theme) private var theme
    @AppStorage("sourcesLayout") private var layout: SourcesLayout = .grid
    @Query(sort: \Source.title) private var sources: [Source]
    @Query(filter: #Predicate<Article> { $0.savedAt != nil }) private var saved: [Article]
    @State private var path = NavigationPath()
    @State private var showsAdd = false
    @State private var showsImport = false
    @State private var pendingUnfollow: Source?

    private let gridColumns = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14),
    ]

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if layout == .grid {
                    gridView
                } else {
                    listView
                }
            }
            .navigationDestination(for: Source.self) { source in
                SourceDetailView(source: source) { unfollow(source) }
            }
            .navigationTitle("Sources")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .cancellationAction) {
                    Button {
                        withAnimation(.snappy) { layout = layout == .grid ? .list : .grid }
                    } label: {
                        Image(systemName: layout == .grid ? "list.bullet" : "square.grid.2x2")
                    }
                    .accessibilityLabel(layout == .grid ? "Show as List" : "Show as Grid")
                    Menu {
                        Button {
                            showsImport = true
                        } label: {
                            Label("Import from Another App", systemImage: "square.and.arrow.down")
                        }
                        if !sources.isEmpty {
                            ShareLink(item: OPMLDocument(sources: sources),
                                      preview: SharePreview("Satellite Sources.opml")) {
                                Label("Export \(sources.count) Sources (OPML)", systemImage: "square.and.arrow.up")
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .accessibilityLabel("More")
                }
                ToolbarItemGroup(placement: .confirmationAction) {
                    Button { showsAdd = true } label: { Image(systemName: "plus") }
                        .accessibilityLabel("Add a Site")
                    Button("Done") { dismiss() }
                }
            }
            .sheet(isPresented: $showsAdd) { AddSourceView() }
            .sheet(isPresented: $showsImport) { ImportView() }
            .confirmationDialog(
                "Unfollow \(pendingUnfollow?.title ?? "")?",
                isPresented: Binding(get: { pendingUnfollow != nil }, set: { if !$0 { pendingUnfollow = nil } }),
                titleVisibility: .visible
            ) {
                Button("Unfollow", role: .destructive) {
                    if let source = pendingUnfollow {
                        pendingUnfollow = nil
                        unfollow(source)
                    }
                }
            } message: {
                Text("Its articles are removed too, apart from any you've saved.")
            }
        }
    }

    private var gridView: some View {
        ScrollView {
            VStack(spacing: 18) {
                VStack(spacing: 10) {
                    NavigationLink {
                        SavedView()
                    } label: {
                        LibraryPillRow(
                            symbol: "bookmark.fill",
                            title: "Saved",
                            detail: saved.isEmpty ? nil : "\(saved.count)"
                        )
                    }
                    .buttonStyle(.plain)

                    NavigationLink {
                        CuratedFeedsView()
                    } label: {
                        LibraryPillRow(
                            symbol: "newspaper.fill",
                            title: "Browse Feeds",
                            detail: "Starter list"
                        )
                    }
                    .buttonStyle(.plain)
                }

                if sources.isEmpty {
                    ContentUnavailableView(
                        "No Sources Yet",
                        systemImage: "dot.radiowaves.up.forward",
                        description: Text("Tap Browse Feeds above to follow starter sites in one tap, or + to paste any website.")
                    )
                    .padding(.top, 24)
                } else {
                    LazyVGrid(columns: gridColumns, spacing: 18) {
                        ForEach(sources) { source in
                            let unread = unreadCount(for: source)
                            NavigationLink(value: source) {
                                VStack(alignment: .leading, spacing: 6) {
                                    SourceArtwork(source: source, unreadCount: unread)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(source.title)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)
                                        Text(source.lastError ?? source.host)
                                            .font(.caption)
                                            .foregroundStyle(source.lastError != nil ? .orange : .secondary)
                                            .lineLimit(1)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                if unread > 0 {
                                    Button {
                                        FeedService.markAllRead(source)
                                    } label: {
                                        Label("Mark All as Read", systemImage: "checkmark.circle")
                                    }
                                }
                                if let site = source.siteURL, site.isHTTP {
                                    Button {
                                        openURL(site)
                                    } label: {
                                        Label("Open Website", systemImage: "safari")
                                    }
                                }
                                Button(role: .destructive) {
                                    pendingUnfollow = source
                                } label: {
                                    Label("Unfollow", systemImage: "trash")
                                }
                            }
                        }
                    }
                }

                if let last = ReadingQueue.lastRefresh, !sources.isEmpty {
                    Text("Checked \(Text(last, style: .relative)) ago. Pull down to check now.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.top, 4)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 24)
        }
        .background(Color(.systemBackground))
        .refreshable { await queue.refresh(context, markIfAtEnd: false) }
    }

    private var listView: some View {
        List {
            Section {
                NavigationLink {
                    SavedView()
                } label: {
                    Label("Saved", systemImage: "bookmark")
                        .badge(saved.count)
                }
                NavigationLink {
                    CuratedFeedsView()
                } label: {
                    Label("Browse Feeds", systemImage: "newspaper")
                }
            }
            Section {
                ForEach(sources) { source in
                    NavigationLink(value: source) {
                        SourceRow(source: source, unreadCount: unreadCount(for: source))
                    }
                }
                .onDelete { offsets in
                    for i in offsets { FeedService.unfollow(sources[i], context: context) }
                    queue.dropDeleted()
                }
            } header: {
                Text("Following")
            } footer: {
                if let last = ReadingQueue.lastRefresh {
                    Text("Checked \(Text(last, style: .relative)) ago. Pull down to check now.")
                }
            }
        }
        .refreshable { await queue.refresh(context, markIfAtEnd: false) }
    }

    private func unreadCount(for source: Source) -> Int {
        source.articles.reduce(0) { $0 + ($1.readAt == nil ? 1 : 0) }
    }

    private func unfollow(_ source: Source) {
        path = NavigationPath()
        Task { @MainActor in
            await Task.yield()
            guard source.modelContext != nil && !source.isDeleted else { return }
            FeedService.unfollow(source, context: context)
            queue.dropDeleted()
        }
    }
}

/// Orbit-style rounded pill row at the top of the Sources grid (Saved, Browse Feeds).
private struct LibraryPillRow: View {
    let symbol: String
    let title: String
    let detail: String?
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(theme.color)
                .frame(width: 22)
            Text(title)
                .font(.body.weight(.semibold))
                .foregroundStyle(.primary)
            Spacer()
            if let detail {
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

struct SourceRow: View {
    let source: Source
    var unreadCount = 0

    var body: some View {
        HStack(spacing: 12) {
            SourceIcon(source: source, size: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(source.title)
                    .lineLimit(1)
                if let error = source.lastError {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .labelStyle(.titleAndIcon)
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .lineLimit(1)
                } else {
                    Text(source.host)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            if unreadCount > 0 {
                Text("\(unreadCount)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct SourceDetailView: View {
    @Bindable var source: Source
    let onUnfollow: () -> Void
    @Environment(\.openURL) private var openURL
    @State private var confirmUnfollow = false
    @State private var opened: Int?

    private var isAlive: Bool { source.modelContext != nil && !source.isDeleted }
    private var recent: [Article] { isAlive ? Array(source.recentArticles.prefix(20)) : [] }

    var body: some View {
        Group {
            if isAlive {
                Form {
                    Section {
                        HStack(spacing: 14) {
                            SourceIcon(source: source, size: 52)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(source.title).font(.headline)
                                Text(source.host).font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 4)
                    }

                    if let error = source.lastError {
                        Section {
                            Label(error, systemImage: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                        } footer: {
                            Text("Satellite keeps trying each time it checks for new articles.")
                        }
                    }

                    Section {
                        Toggle("Always Load Full Article", isOn: $source.alwaysFullText)
                    } footer: {
                        Text("For sites whose feed only has a summary. Satellite fetches each article's web page and keeps just the text.")
                    }

                    if !recent.isEmpty {
                        Section("Recent") {
                            ForEach(Array(recent.enumerated()), id: \.element.key) { i, article in
                                Button { opened = i } label: {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(article.title)
                                            .font(.subheadline.weight(article.isRead ? .regular : .semibold))
                                            .foregroundStyle(article.isRead ? .secondary : .primary)
                                            .lineLimit(2)
                                        Text(article.date.articleDate)
                                            .font(.caption)
                                            .foregroundStyle(.tertiary)
                                    }
                                }
                            }
                        }
                    }

                    Section {
                        Button("Mark All as Read") { FeedService.markAllRead(source) }
                        if let site = source.siteURL, site.isHTTP {
                            Button("Open Website") { openURL(site) }
                        }
                        Button("Unfollow", role: .destructive) { confirmUnfollow = true }
                    } footer: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(source.feedURL.absoluteString).textSelection(.enabled)
                            if let last = source.lastRefreshed {
                                Text("Checked \(Text(last, style: .relative)) ago")
                            }
                        }
                    }
                }
                .navigationTitle(source.title)
                .navigationBarTitleDisplayMode(.inline)
                .confirmationDialog("Unfollow \(source.title)?", isPresented: $confirmUnfollow, titleVisibility: .visible) {
                    Button("Unfollow", role: .destructive) { onUnfollow() }
                } message: {
                    Text("Its articles are removed too, apart from any you've saved.")
                }
                .fullScreenCover(item: Binding(get: { opened.map { OpenedIndex(value: $0) } }, set: { opened = $0?.value })) { item in
                    StaticReaderView(articles: recent, start: item.value)
                }
            }
        }
    }
}

struct OpenedIndex: Identifiable {
    let value: Int
    var id: Int { value }
}

struct SavedView: View {
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<Article> { $0.savedAt != nil }, sort: [SortDescriptor(\Article.savedAt, order: .reverse)])
    private var saved: [Article]
    @State private var opened: Int?
    @State private var searchText = ""

    private var filteredSaved: [Article] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return saved }
        return saved.filter { article in
            article.title.localizedCaseInsensitiveContains(query)
                || (article.source?.title.localizedCaseInsensitiveContains(query) ?? false)
                || article.author.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        Group {
            if saved.isEmpty {
                ContentUnavailableView("Nothing Saved", systemImage: "bookmark",
                                       description: Text("Tap the bookmark under an article to keep it here."))
            } else if filteredSaved.isEmpty {
                ContentUnavailableView.search(text: searchText)
            } else {
                List {
                    ForEach(Array(filteredSaved.enumerated()), id: \.element.key) { i, article in
                        Button { opened = i } label: {
                            HStack(alignment: .top, spacing: 12) {
                                SourceIcon(source: article.source, size: 28)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(article.title)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(2)
                                    Text([article.source?.title, article.date.articleDate].compactMap { $0 }.joined(separator: " · "))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .swipeActions {
                            Button("Remove", role: .destructive) {
                                article.savedAt = nil
                                try? context.save()
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Saved")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: "Search saved")
        .fullScreenCover(item: Binding(get: { opened.map { OpenedIndex(value: $0) } }, set: { opened = $0?.value })) { item in
            StaticReaderView(articles: filteredSaved, start: item.value)
        }
    }
}
