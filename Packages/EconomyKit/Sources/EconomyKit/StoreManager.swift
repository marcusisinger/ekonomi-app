#if canImport(Combine)
import Foundation
import Combine
#if canImport(StoreKit)
import StoreKit
#endif

/// Pro entitlement: one paid non-consumable purchase plus a free 7-day trial
/// IAP. Observed by the paywall and the gated views.
public final class StoreManager: ObservableObject {
    public static let shared = StoreManager()

    public static let productID = "com.isinger.Riksdaler.pro"
    public static let trialProductID = "com.isinger.Riksdaler.pro.trial"
    private static let trialStartKey = "proTrialIAPStart"

    private let defaults: UserDefaults
    #if canImport(StoreKit)
    private var trialExpiryTask: Task<Void, Never>?
    #endif

    @Published public private(set) var hasPurchased = false
    @Published public private(set) var isLoadingProducts = false
    @Published public private(set) var purchaseError: String?
    @Published public private(set) var trialStartDate: Date?
    #if canImport(StoreKit)
    @Published public private(set) var product: Product?
    @Published public private(set) var trialProduct: Product?
    #endif

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        trialStartDate = defaults.object(forKey: Self.trialStartKey) as? Date
        #if canImport(StoreKit)
        Task { [weak self] in await self?.scheduleTrialExpiry() }
        Task { [weak self] in await self?.refreshEntitlements() }
        Task.detached { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let transaction) = result {
                    await transaction.finish()
                }
                await self?.refreshEntitlements()
            }
        }
        #endif
    }

    public var isTrialActive: Bool { ProTrial.isActive(startDate: trialStartDate) }
    public var trialDaysRemaining: Int { ProTrial.daysRemaining(startDate: trialStartDate) }

    public var isPro: Bool {
        #if DEBUG
        // UI tests / screenshots: force the free tier or unlock Pro without a purchase.
        if CommandLine.arguments.contains("-EkFree") { return false }
        if CommandLine.arguments.contains("-EkPro") { return true }
        #endif
        return hasPurchased || isTrialActive
    }

    #if canImport(StoreKit)
    @MainActor
    public func loadProducts() async {
        isLoadingProducts = true
        defer { isLoadingProducts = false }
        purchaseError = nil
        do {
            let products = try await Product.products(for: [Self.productID, Self.trialProductID])
            product = products.first { $0.id == Self.productID }
            trialProduct = products.first { $0.id == Self.trialProductID }
            if product == nil || trialProduct == nil {
                // Empty results mean a product is not available in ASC or the
                // StoreKit configuration is not attached to the scheme.
                purchaseError = EconomyLocale.isSwedish
                    ? "Kunde inte hämta Pro-produkterna. Kontrollera att båda IAP:erna finns i App Store Connect och att StoreKit-konfigurationen är vald i schemat."
                    : "Could not fetch the Pro products. Check that both IAPs exist in App Store Connect and that the StoreKit configuration is selected in the scheme."
            }
        } catch {
            purchaseError = error.localizedDescription
        }
    }

    @MainActor
    public func purchase() async {
        guard let product else {
            purchaseError = "Product not loaded"
            return
        }
        await purchase(product)
    }

    @MainActor
    public func purchaseTrial() async {
        guard let trialProduct else {
            purchaseError = EconomyLocale.isSwedish
                ? "Provperioden kunde inte hämtas."
                : "The trial could not be loaded."
            return
        }
        await purchase(trialProduct)
    }

    @MainActor
    private func purchase(_ product: Product) async {
        purchaseError = nil
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                switch verification {
                case .verified(let transaction):
                    if transaction.productID == Self.trialProductID {
                        recordTrialStart(transaction.purchaseDate)
                    } else if transaction.productID == Self.productID {
                        hasPurchased = true
                    }
                    await transaction.finish()
                    await refreshEntitlements()
                case .unverified:
                    purchaseError = "Purchase could not be verified"
                }
            case .userCancelled, .pending:
                break
            @unknown default:
                break
            }
        } catch {
            purchaseError = error.localizedDescription
        }
    }

    @MainActor
    public func restore() async {
        purchaseError = nil
        do {
            try await AppStore.sync()
            await refreshEntitlements()
        } catch {
            purchaseError = error.localizedDescription
        }
    }

    @MainActor
    public func refreshEntitlements() async {
        var owned = false
        var trialDate: Date?
        var sawTrialTransaction = false
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else { continue }
            if transaction.productID == Self.productID {
                if transaction.revocationDate == nil { owned = true }
            } else if transaction.productID == Self.trialProductID {
                sawTrialTransaction = true
                guard transaction.revocationDate == nil else { continue }
                if let trialDate, trialDate <= transaction.purchaseDate { continue }
                trialDate = transaction.purchaseDate
            }
        }
        hasPurchased = owned
        if let trialDate {
            recordTrialStart(trialDate)
        } else if sawTrialTransaction {
            // A revoked trial must not remain active from the local cache.
            trialStartDate = nil
            defaults.removeObject(forKey: Self.trialStartKey)
        }
        scheduleTrialExpiry()
    }

    /// Refresh entitlements when the seven-day trial ends, even if the app
    /// stays open. StoreKit does not emit a date-based expiry update itself.
    @MainActor
    private func scheduleTrialExpiry() {
        trialExpiryTask?.cancel()
        guard let trialStartDate, !hasPurchased else { return }
        let remaining = ProTrial.duration - Date().timeIntervalSince(trialStartDate)
        guard remaining > 0 else { return }
        trialExpiryTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(remaining))
            guard !Task.isCancelled else { return }
            await self?.refreshEntitlements()
        }
    }

    private func recordTrialStart(_ date: Date) {
        // Keep the earliest purchase date so restoring an old transaction can
        // never extend the trial. The receipt date survives app reinstalls.
        if let trialStartDate, trialStartDate < date { return }
        trialStartDate = date
        defaults.set(date, forKey: Self.trialStartKey)
        scheduleTrialExpiry()
    }
    #endif
}
#endif
