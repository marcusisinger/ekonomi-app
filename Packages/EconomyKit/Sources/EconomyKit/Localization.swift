import Foundation

/// Locale helpers shared across features (ported from loan-app).
public enum EconomyLocale {
    public static var languageCode: String {
        String(Locale.preferredLanguages.first?.prefix(2) ?? "en")
    }

    public static var isSwedish: Bool {
        languageCode == "sv"
    }
}
