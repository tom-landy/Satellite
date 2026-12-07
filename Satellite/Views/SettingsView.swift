import StoreKit
import SwiftData
import SwiftUI

struct SettingsView: View {
    @AppStorage(AccentTheme.storageKey) private var theme: AccentTheme = .standard
    @AppStorage(AccentTheme.matchIconKey) private var matchIcon = false
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .system
    @AppStorage(Typeface.storageKey) private var typeface: Typeface = .system
    @AppStorage(ReaderStyle.scaleKey) private var textScale = 1.0
    @Environment(ReadingQueue.self) private var queue
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(filter: #Predicate<Article> { $0.readAt == nil }) private var unread: [Article]
    @ScaledMetric(relativeTo: .body) private var bodySize: CGFloat = 17
    @State private var confirmMarkAll = false

    private let columns = [GridItem(.adaptive(minimum: 58), spacing: 14)]

    var body: some View {
        NavigationStack {
          ScrollViewReader { proxy in
            Form {
                Section {
                    LogoView(theme: theme)
                        .frame(width: 120, height: 120)
                        .clipShape(RoundedRectangle(cornerRadius: 27, style: .continuous))
                        .shadow(color: theme.color.opacity(0.35), radius: 20, y: 6)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .listRowBackground(Color.clear)
                        .animation(.easeInOut(duration: 0.25), value: theme)
                }

                Section("Appearance") {
                    HStack(spacing: 10) {
                        ForEach(AppAppearance.allCases) { option in
                            AppearanceCard(option: option, selected: option == appearance) {
                                withAnimation(.easeInOut(duration: 0.2)) { appearance = option }
                            }
                        }
                    }
                    .padding(.vertical, 6)
                }

                Section {
                    LazyVGrid(columns: columns, spacing: 16) {
                        ForEach(AccentTheme.allCases) { option in
                            Swatch(theme: option, selected: option == theme) {
                                withAnimation(.snappy) { theme = option }
                            }
                        }
                    }
                    .padding(.vertical, 6)
                    Toggle("Match App Icon", isOn: $matchIcon)
                } header: {
                    Text("Colour")
                } footer: {
                    Text("Also changes the app icon on the Home Screen.")
                }

                Section {
                    Picker("Typeface", selection: $typeface) {
                        ForEach(Typeface.allCases) { Text($0.name).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowSeparator(.hidden)
                    TextSizeControl(scale: $textScale, typeface: typeface)
                    Text("The quick brown fox reads the whole article, then swipes to the next.")
                        .font(.system(size: bodySize * textScale, design: typeface.design))
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 4)
                } header: {
                    Text("Reading")
                } footer: {
                    Text("Text size also follows the size set in iOS Settings → Display & Brightness.")
                }

                Section {
                    Button("Mark All as Read") { confirmMarkAll = true }
                        .disabled(unread.isEmpty)
                        .confirmationDialog("Mark ^[\(unread.count) article](inflect: true) as read?",
                                            isPresented: $confirmMarkAll, titleVisibility: .visible) {
                            Button("Mark All as Read", role: .destructive) { queue.markAllRead(context) }
                        } message: {
                            Text("Every unread article is marked read, in every view. You can still swipe back to them, and saved articles stay in Saved.")
                        }
                } footer: {
                    Text("Marks every unread article as read across all sources.")
                }

                TipJarSection()
                    .id("tips")

                Section("About") {
                    LabeledContent("Version", value: Self.version)
                }
            }
            .onAppear {
                // Screenshots: -demoScrollTips YES opens Settings at Support Satellite.
                if DemoData.isActive && UserDefaults.standard.bool(forKey: "demoScrollTips") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                        proxy.scrollTo("tips", anchor: .center)
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .onChange(of: theme) { _, new in new.applyIcon(matchIcon) }
            .onChange(of: matchIcon) { _, new in theme.applyIcon(new) }
          }
        }
    }

    private static var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
    }
}

/// Smaller and larger buttons either side of the current step.
private struct TextSizeControl: View {
    @Binding var scale: Double
    let typeface: Typeface

    private var step: Int {
        ReaderStyle.scales.firstIndex { $0 >= scale - 0.001 } ?? 2
    }

    var body: some View {
        HStack {
            Button { move(-1) } label: {
                Image(systemName: "textformat.size.smaller").frame(width: 44, height: 32)
            }
            .disabled(step == 0)
            .accessibilityLabel("Smaller Text")
            Spacer()
            HStack(spacing: 6) {
                ForEach(ReaderStyle.scales.indices, id: \.self) { i in
                    Circle()
                        .fill(i == step ? Color.accentColor : Color.primary.opacity(0.15))
                        .frame(width: 6, height: 6)
                }
            }
            .accessibilityHidden(true)
            Spacer()
            Button { move(1) } label: {
                Image(systemName: "textformat.size.larger").frame(width: 44, height: 32)
            }
            .disabled(step == ReaderStyle.scales.count - 1)
            .accessibilityLabel("Larger Text")
        }
        .buttonStyle(.borderless)
        .accessibilityElement(children: .contain)
        .accessibilityValue("\(Int(scale * 100)) percent")
    }

    private func move(_ by: Int) {
        let next = min(max(0, step + by), ReaderStyle.scales.count - 1)
        withAnimation(.snappy) { scale = ReaderStyle.scales[next] }
    }
}

private struct Swatch: View {
    let theme: AccentTheme
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack {
                    Circle()
                        .fill(theme.gradient)
                        .frame(width: 44, height: 44)
                    if selected {
                        Image(systemName: "checkmark")
                            .font(.subheadline.weight(.heavy))
                            .foregroundStyle(.black)
                    }
                }
                .padding(4)
                .overlay {
                    Circle().strokeBorder(selected ? theme.color : .clear, lineWidth: 2.5)
                }
                Text(theme.name)
                    .font(.caption2.weight(selected ? .bold : .regular))
                    .foregroundStyle(selected ? .primary : .secondary)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(theme.name)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct TipJarSection: View {
    @Environment(\.theme) private var theme
    private let tipJar = TipJar.shared

    var body: some View {
        Section {
            if let thanks = tipJar.thankYouMessage {
                Label(thanks, systemImage: "heart.fill")
                    .foregroundStyle(theme.color)
            }
            if tipJar.isLoading && tipJar.products.isEmpty {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Loading tip options…")
                        .foregroundStyle(.secondary)
                }
            } else if tipJar.products.isEmpty && DemoData.isActive {
                // Screenshots and App Review's tip screenshot: the real rows, with the prices set in
                // App Store Connect, without asking StoreKit.
                ForEach(TipJar.tiers) { tier in
                    TipRow(emoji: tier.emoji, title: tier.title, price: tier.demoPrice, isPurchasing: false)
                }
            } else if tipJar.products.isEmpty {
                HStack {
                    Text("Tips aren't available right now.")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Retry") {
                        Task { await tipJar.loadProducts() }
                    }
                }
            } else {
                ForEach(tipJar.products, id: \.id) { product in
                    let tier = tipJar.tier(for: product)
                    Button {
                        Task { await tipJar.purchase(product) }
                    } label: {
                        TipRow(emoji: tier?.emoji ?? "☕", title: tier?.title ?? product.displayName,
                               price: product.displayPrice, isPurchasing: tipJar.purchasingID == product.id)
                    }
                    .disabled(tipJar.purchasingID != nil)
                }
            }
        } header: {
            Text("Support Satellite")
        } footer: {
            Text("Satellite is free with every feature included. Optional tips support independent development by Warhound.")
        }
        .task { await tipJar.loadProducts() }
        .alert(tipJar.errorMessage ?? "", isPresented: Binding(
            get: { tipJar.errorMessage != nil },
            set: { if !$0 { tipJar.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        }
    }
}

/// One tip: emoji, name, and the price in a pill of the theme colour.
private struct TipRow: View {
    let emoji: String
    let title: String
    let price: String
    let isPurchasing: Bool
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 12) {
            Text(emoji)
                .font(.body)
                .frame(width: 24)
            Text(title)
                .foregroundStyle(.primary)
            Spacer()
            if isPurchasing {
                ProgressView()
            } else {
                Text(price)
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(AccentTheme.onColor)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(theme.color, in: Capsule())
            }
        }
    }
}
