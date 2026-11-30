import Foundation
import Observation
import StoreKit
import TimeCore

/// StoreKit 2 entitlements for WhenTogether Pro (lifetime purchase or yearly subscription).
@Observable
@MainActor
final class ProStore {
    static let lifetimeID = "whentogether.pro.lifetime"
    static let yearlyID = "whentogether.pro.yearly"
    static let productIDs = [lifetimeID, yearlyID]

    private(set) var products: [Product] = []
    private(set) var isPro: Bool
    private(set) var activeProductID: String?
    private(set) var isLoadingProducts = false
    private(set) var isRestoring = false
    var message: String?

    private var updatesTask: Task<Void, Never>?

    init() {
        // Cached value so that the UI (and widgets) don't flash "Free" at launch.
        isPro = AppGroup.defaults.bool(forKey: SharedKeys.isProCache)
        updatesTask = Task { [weak self] in
            for await update in Transaction.updates {
                if case .verified(let transaction) = update {
                    await transaction.finish()
                }
                await self?.refreshEntitlements()
            }
        }
        Task { [weak self] in
            await self?.refreshEntitlements()
            await self?.loadProducts()
        }
    }

    var lifetime: Product? { products.first { $0.id == Self.lifetimeID } }
    var yearly: Product? { products.first { $0.id == Self.yearlyID } }

    func loadProducts() async {
        guard products.isEmpty, !isLoadingProducts else { return }
        isLoadingProducts = true
        defer { isLoadingProducts = false }
        do {
            let loaded = try await Product.products(for: Self.productIDs)
            let lifetimeID = Self.lifetimeID
            products = loaded.sorted { ($0.id == lifetimeID ? 0 : 1) < ($1.id == lifetimeID ? 0 : 1) }
        } catch {
            message = String(localized: "The App Store is unavailable right now. Please try again later.")
        }
    }

    /// Recomputes Pro from current entitlements (verified, not revoked, not expired).
    func refreshEntitlements() async {
        var pro = false
        var active: String?
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result,
                  Self.productIDs.contains(transaction.productID),
                  transaction.revocationDate == nil
            else { continue }
            if let expiration = transaction.expirationDate, expiration < Date() { continue }
            pro = true
            if active != Self.lifetimeID { active = transaction.productID }
        }
        isPro = pro
        activeProductID = active
        AppGroup.defaults.set(pro, forKey: SharedKeys.isProCache)
    }

    func handle(_ result: Product.PurchaseResult) async {
        switch result {
        case .success(let verification):
            switch verification {
            case .verified(let transaction):
                await transaction.finish()
                await refreshEntitlements()
                message = String(localized: "Thank you! WhenTogether Pro is unlocked.")
            case .unverified:
                message = String(localized: "The purchase could not be verified.")
            }
        case .pending:
            message = String(localized: "The purchase is pending approval.")
        case .userCancelled:
            break
        @unknown default:
            break
        }
    }

    /// "Restore Purchases": syncs with the App Store (may ask the user to sign in).
    func restore() async {
        isRestoring = true
        defer { isRestoring = false }
        do {
            try await AppStore.sync()
        } catch {
            message = String(localized: "Restore failed. Check your connection and Apple Account.")
            return
        }
        await refreshEntitlements()
        message = isPro
            ? String(localized: "Your purchases have been restored.")
            : String(localized: "No previous purchase was found for this Apple Account.")
    }
}
