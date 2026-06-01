import StoreKit
import SwiftUI

/// StoreKit 2 one-time non-consumable unlock for Suncast Pro.
@MainActor
final class EntitlementStore: ObservableObject {
    static let shared = EntitlementStore()
    static let productID = "com.duolaameng.suncast.pro"

    @Published private(set) var isUnlocked: Bool
    @Published private(set) var product: Product?
    private let key = "suncast_pro_unlocked"

    init() {
        isUnlocked = UserDefaults.standard.bool(forKey: key)
        // For deterministic UI tests, --reset must stay locked and NOT restore from the
        // StoreKit test environment (a prior test's transaction can linger in the simulator).
        if ProcessInfo.processInfo.arguments.contains("--reset") { return }
        Task { await observeTransactions(); await refresh(); await loadProduct() }
    }

    var displayPrice: String { product?.displayPrice ?? "$7.99" }

    func loadProduct() async {
        product = try? await Product.products(for: [Self.productID]).first
    }

    func refresh() async {
        for await result in Transaction.currentEntitlements {
            if case .verified(let txn) = result, txn.productID == Self.productID {
                setUnlocked(true); return
            }
        }
    }

    private func observeTransactions() async {
        Task.detached {
            for await result in Transaction.updates {
                if case .verified(let txn) = result, txn.productID == Self.productID {
                    await self.setUnlocked(true); await txn.finish()
                }
            }
        }
    }

    @discardableResult
    func purchase() async throws -> Bool {
        var prod = product
        if prod == nil { prod = try await Product.products(for: [Self.productID]).first }
        guard let prod else { return false }
        let result = try await prod.purchase()
        if case .success(let v) = result, case .verified(let txn) = v {
            setUnlocked(true); await txn.finish(); return true
        }
        return false
    }

    func restore() async throws {
        try await AppStore.sync(); await refresh()
    }

    func setUnlocked(_ v: Bool) { isUnlocked = v; UserDefaults.standard.set(v, forKey: key) }
}
