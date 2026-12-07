import Foundation
import Observation
import StoreKit

/// Optional consumable tip jar powered by StoreKit 2.
/// Every feature in Satellite is free; tips simply support independent development.
@MainActor
@Observable
final class TipJar {
    static let shared = TipJar()

    struct Tier: Identifiable {
        let id: String
        let title: String
        let emoji: String
        /// Shown only in demo mode (screenshots), where StoreKit isn't asked. Real prices come from
        /// App Store Connect; keep these in step with it.
        let demoPrice: String
    }

    static let tiers: [Tier] = [
        Tier(id: "com.warhound.satellite.tips.coffee", title: "Coffee", emoji: "☕", demoPrice: "£2.99"),
        Tier(id: "com.warhound.satellite.tips.sandwich", title: "Sandwich", emoji: "🥪", demoPrice: "£4.99"),
        Tier(id: "com.warhound.satellite.tips.lunch", title: "Lunch", emoji: "🍽️", demoPrice: "£9.99"),
        Tier(id: "com.warhound.satellite.tips.dinner", title: "Dinner", emoji: "🍷", demoPrice: "£99.99"),
    ]

    private(set) var products: [Product] = []
    private(set) var isLoading = false
    private(set) var purchasingID: String?
    var thankYouMessage: String?
    var errorMessage: String?

    private var updatesTask: Task<Void, Never>?

    private init() {}

    /// Starts observing StoreKit transaction updates so interrupted or Ask-to-Buy tips finish cleanly.
    func startObservingTransactions() {
        guard updatesTask == nil else { return }
        updatesTask = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let transaction) = result {
                    await transaction.finish()
                    await MainActor.run {
                        self?.thankYouMessage = "Thank you for supporting Satellite!"
                    }
                }
            }
        }
    }

    func loadProducts() async {
        guard products.isEmpty, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let ids = Self.tiers.map(\.id)
            let fetched = try await Product.products(for: ids)
            let order = Dictionary(uniqueKeysWithValues: ids.enumerated().map { ($1, $0) })
            products = fetched.sorted { (order[$0.id] ?? 99) < (order[$1.id] ?? 99) }
        } catch {
            products = []
        }
    }

    func tier(for product: Product) -> Tier? {
        Self.tiers.first { $0.id == product.id }
    }

    func purchase(_ product: Product) async {
        guard purchasingID == nil else { return }
        purchasingID = product.id
        errorMessage = nil
        defer { purchasingID = nil }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                switch verification {
                case .verified(let transaction):
                    await transaction.finish()
                    thankYouMessage = "Thank you for supporting Warhound and Satellite!"
                case .unverified:
                    errorMessage = "The App Store couldn't verify this purchase."
                }
            case .pending:
                thankYouMessage = "Your tip is pending approval. Thank you!"
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
