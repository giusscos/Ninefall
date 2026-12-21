import Foundation
import Observation
import StoreKit

/// In-app purchases with StoreKit 2.
/// - `plus`: non-consumable "Ninefall Plus" (free Continue every game, Daily archive, themes).
/// - `continues10`: consumable pack of 10 Continues.
/// Product IDs must match App Store Connect and Ninefall.storekit.
@Observable
final class Store {
    static let plusID = "com.giusscos.ninefall.plus"
    static let continues10ID = "com.giusscos.ninefall.continues10"
    static let continuesPerPack = 10

    enum PurchaseState: Equatable { case idle, purchasing, pending, failed(String) }

    private(set) var products: [String: Product] = [:]
    private(set) var isPlus: Bool
    private(set) var state: PurchaseState = .idle

    @ObservationIgnored private let continues: Continues
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var updatesTask: Task<Void, Never>?

    init(continues: Continues, defaults: UserDefaults = .standard) {
        self.continues = continues
        self.defaults = defaults
        // Cached so Plus works offline at launch; refreshed from StoreKit right after.
        isPlus = defaults.bool(forKey: "isPlus")
    }

    var plus: Product? { products[Self.plusID] }
    var continuesPack: Product? { products[Self.continues10ID] }

    /// Localized price, once StoreKit has loaded the product.
    func price(_ id: String) -> String? {
        if let p = products[id] { return p.displayPrice }
        #if DEBUG
        // Screenshot runs launch without the StoreKit config, so show the real US prices.
        if Screenshots.scene != nil { return id == Self.plusID ? "$2.99" : "$0.99" }
        #endif
        return nil
    }

    /// Loads products, applies past purchases, and listens for new transactions
    /// (Ask to Buy approvals, purchases made on other devices, refunds).
    func start() {
        guard updatesTask == nil else { return }
        updatesTask = Task { [weak self] in
            for await result in Transaction.updates {
                await self?.handle(result)
            }
        }
        Task {
            await loadProducts()
            await refreshEntitlements()
            for await result in Transaction.unfinished { await handle(result) }
        }
    }

    func loadProducts() async {
        guard let list = try? await Product.products(for: [Self.plusID, Self.continues10ID]) else { return }
        products = Dictionary(uniqueKeysWithValues: list.map { ($0.id, $0) })
    }

    func buy(_ product: Product) async {
        state = .purchasing
        do {
            switch try await product.purchase() {
            case .success(let result):
                await handle(result)
                state = .idle
            case .pending:
                state = .pending
            case .userCancelled:
                state = .idle
            @unknown default:
                state = .idle
            }
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    /// "Restore Purchases": syncs with the App Store (may ask the player to sign in).
    func restore() async {
        try? await AppStore.sync()
        await refreshEntitlements()
    }

    func refreshEntitlements() async {
        var owned = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let t) = result, t.productID == Self.plusID, t.revocationDate == nil { owned = true }
        }
        setPlus(owned)
    }

    private func handle(_ result: VerificationResult<Transaction>) async {
        guard case .verified(let t) = result else { return }   // ignore anything StoreKit can't verify
        switch t.productID {
        case Self.plusID:
            setPlus(t.revocationDate == nil)
        case Self.continues10ID:
            // Credit each consumable transaction exactly once.
            let key = "credited.\(t.id)"
            if t.revocationDate == nil && !defaults.bool(forKey: key) {
                continues.add(Self.continuesPerPack)
                defaults.set(true, forKey: key)
            }
        default:
            break
        }
        await t.finish()
    }

    private func setPlus(_ value: Bool) {
        isPlus = value
        defaults.set(value, forKey: "isPlus")
    }
}
