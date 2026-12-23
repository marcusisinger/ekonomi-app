#if canImport(Combine)
import Foundation
import Combine
#if canImport(StoreKit)
import StoreKit
#endif

/// Pro entitlement: one-time non-consumable purchase plus the in-app trial
/// in `ProTrial`. Observed by the paywall and the gated views.
public final class StoreManager: ObservableObject {
    public static let shared = StoreManager()

    public static let productID = "com.isinger.Riksdaler.pro"

    private let defaults: UserDefaults

    @Published public private(set) var hasPurchased = false
    @Published public private(set) var isLoadingProducts = false
    @Published public private(set) var purchaseError: String?
    #if canImport(StoreKit)
    @Published public private(set) var product: Product?
    #endif

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        ProTrial.startIfNeeded(in: defaults)
        #if DEBUG
        if CommandLine.arguments.contains("-EkPro") {
            UserDefaults.standard.set(true, forKey: "debugPro")
        }
        #endif
        #if canImport(StoreKit)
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

    public var isTrialActive: Bool { ProTrial.isActive(in: defaults) }
    public var trialDaysRemaining: Int { ProTrial.daysRemaining(in: defaults) }

    #if DEBUG
    public var debugPro: Bool {
        get { ProTrial.debugPro }
        set { ProTrial.debugPro = newValue }
    }
    #else
    public var debugPro: Bool { false }
    #endif

    public var isPro: Bool {
        hasPurchased || isTrialActive || debugPro
    }

    #if canImport(StoreKit)
    @MainActor
    public func loadProducts() async {
        isLoadingProducts = true
        defer { isLoadingProducts = false }
        do {
            product = try await Product.products(for: [Self.productID]).first
            if product == nil {
                // Empty result (not an error) means the product is not
                // available: usually the StoreKit config is not attached
                // to the scheme, or the product is not live in App Store
                // Connect. Say so instead of leaving a silently dead button.
                purchaseError = EconomyLocale.isSwedish
                    ? "Kunde inte hämta produkten. Kontrollera att StoreKit-konfigurationen är vald i schemat."
                    : "Could not fetch the product. Check that the StoreKit configuration is selected in the scheme."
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
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                switch verification {
                case .verified(let transaction):
                    hasPurchased = true
                    await transaction.finish()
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
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               transaction.productID == Self.productID,
               transaction.revocationDate == nil {
                owned = true
            }
        }
        hasPurchased = owned
    }
    #endif
}
#endif
