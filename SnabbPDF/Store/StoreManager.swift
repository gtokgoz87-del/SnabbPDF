import Foundation
import StoreKit

enum ProFeature: String, CaseIterable {
    case merge, compress, sign, toImages
}

/// StoreKit 2: one subscription (monthly) + one non-consumable (lifetime). Either unlocks Pro.
@MainActor
final class StoreManager: ObservableObject {
    static let monthlyID = "se.example.snabbpdf.pro.monthly"
    static let lifetimeID = "se.example.snabbpdf.pro.lifetime"
    static let productIDs = [lifetimeID, monthlyID]

    /// Free tries per Pro tool before the paywall appears.
    static let freeUsesPerFeature = 2

    @Published private(set) var products: [Product] = []
    @Published private(set) var isPro = false
    @Published private(set) var purchaseInFlight = false
    @Published private var usage: [String: Int]

    private var updatesTask: Task<Void, Never>?

    init() {
        usage = (UserDefaults.standard.dictionary(forKey: "freeUsage") as? [String: Int]) ?? [:]
        updatesTask = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let transaction) = result { await transaction.finish() }
                await self?.refreshEntitlements()
            }
        }
        Task { [weak self] in
            await self?.loadProducts()
            await self?.refreshEntitlements()
        }
    }

    // MARK: Free uses

    func remaining(_ feature: ProFeature) -> Int {
        max(0, Self.freeUsesPerFeature - usage[feature.rawValue, default: 0])
    }

    func canUse(_ feature: ProFeature) -> Bool {
        isPro || remaining(feature) > 0
    }

    func consume(_ feature: ProFeature) {
        guard !isPro else { return }
        usage[feature.rawValue, default: 0] += 1
        UserDefaults.standard.set(usage, forKey: "freeUsage")
    }

    // MARK: StoreKit

    func loadProducts() async {
        do {
            let loaded = try await Product.products(for: Self.productIDs)
            products = loaded.sorted { first, _ in first.id == Self.lifetimeID }
        } catch {
            products = []
        }
    }

    func refreshEntitlements() async {
        var unlocked = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               Self.productIDs.contains(transaction.productID),
               transaction.revocationDate == nil {
                unlocked = true
            }
        }
        isPro = unlocked
    }

    func purchase(_ product: Product) async {
        purchaseInFlight = true
        defer { purchaseInFlight = false }
        do {
            let result = try await product.purchase()
            if case .success(let verification) = result, case .verified(let transaction) = verification {
                await transaction.finish()
                await refreshEntitlements()
            }
        } catch {
            // Cancelled or failed; the paywall simply stays open.
        }
    }

    func restore() async {
        try? await AppStore.sync()
        await refreshEntitlements()
    }
}
