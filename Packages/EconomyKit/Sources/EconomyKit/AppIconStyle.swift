import Foundation

/// Curated app-icon packs. Raw values match the asset-catalog icon-set names.
/// The primary Bookman icon is always available; the other packs are Pro.
public enum AppIconStyle: String, CaseIterable, Identifiable, Sendable {
    case bookman = "AppIcon"
    case lato = "AppIcon-Lato"
    case flat = "AppIcon-Flat"
    case ocean = "AppIcon-Ocean"
    case bill = "AppIcon-Bill"
    case card = "AppIcon-Card"

    public var id: String { rawValue }

    /// `nil` asks UIKit to restore the primary icon.
    public var alternateIconName: String? {
        self == .bookman ? nil : rawValue
    }

    public var isProOnly: Bool { self != .bookman }
    public var previewName: String { rawValue + "-Preview" }

    public static let persistenceKey = "appIconStyle"

    /// Returns the saved pack when Pro is available, otherwise the primary icon.
    /// The saved choice is deliberately left intact so it can return after Pro.
    public static func saved(in defaults: UserDefaults, isPro: Bool) -> AppIconStyle {
        guard isPro,
              let rawValue = defaults.string(forKey: persistenceKey),
              let style = AppIconStyle(rawValue: rawValue) else {
            return .bookman
        }
        return style
    }

    public func save(in defaults: UserDefaults) {
        defaults.set(rawValue, forKey: Self.persistenceKey)
    }
}
