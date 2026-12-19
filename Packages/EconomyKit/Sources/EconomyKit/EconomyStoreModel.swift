#if canImport(SwiftUI)
import SwiftUI
import Combine

/// Observable wrapper around `EconomyStore` for SwiftUI views. The store itself
/// stays plain Swift (Linux-testable); this shim is the only reactive wiring.
public final class EconomyStoreModel: ObservableObject {
    @Published public private(set) var values: EconomyValues
    @Published public private(set) var tabRequest: EconomyTab?

    private let store: EconomyStore
    private var token: UUID?

    public init(store: EconomyStore = .shared) {
        self.store = store
        self.values = store.values
        self.tabRequest = store.pendingTabRequest
        self.token = store.observe { [weak self] values, tab in
            guard let self else { return }
            if Thread.isMainThread {
                self.apply(values: values, tab: tab)
            } else {
                DispatchQueue.main.async { self.apply(values: values, tab: tab) }
            }
        }
    }

    deinit {
        if let token { store.removeObserver(token) }
    }

    private func apply(values: EconomyValues, tab: EconomyTab?) {
        self.values = values
        self.tabRequest = tab
    }
}
#endif