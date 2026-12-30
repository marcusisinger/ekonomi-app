#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

/// Applies the saved icon pack through UIKit's alternate-icon API.
/// The saved preference is kept even if the system rejects a change, so a
/// later launch can retry it and the Settings UI remains predictable.
@MainActor
final class AppIconSwitcher: ObservableObject {
    static let shared = AppIconSwitcher()

    @Published private(set) var selectedStyle: AppIconStyle
    @Published private(set) var isUpdating = false
    @Published var errorMessage: String?

    private let defaults: UserDefaults

    private init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        selectedStyle = AppIconStyle.saved(in: defaults, isPro: true)
    }

    /// Restores the saved pack when Pro is available, or the primary icon for
    /// free users. The saved Pro choice is not erased during a free interval.
    func applySavedStyle(isPro: Bool) {
        let style = AppIconStyle.saved(in: defaults, isPro: isPro)
        selectedStyle = style
        apply(style)
    }

    func select(_ style: AppIconStyle) {
        selectedStyle = style
        style.save(in: defaults)
        apply(style)
    }

    private func apply(_ style: AppIconStyle) {
        guard !isUpdating else { return }
        let requestedName = style.alternateIconName
        guard UIApplication.shared.alternateIconName != requestedName else {
            return
        }
        isUpdating = true
        UIApplication.shared.setAlternateIconName(requestedName) { [weak self] error in
            Task { @MainActor in
                guard let self else { return }
                self.isUpdating = false
                if error != nil {
                    self.errorMessage = EconomyLocale.isSwedish
                        ? "App-ikonen kunde inte ändras. Försök igen."
                        : "The app icon could not be changed. Please try again."
                } else {
                    self.errorMessage = nil
                }
            }
        }
    }
}
#endif
