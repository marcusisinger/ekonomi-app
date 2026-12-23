import Foundation

/// Locale helpers shared across features (ported from loan-app).
public enum EconomyLocale {
    public static var languageCode: String {
        String(Locale.preferredLanguages.first?.prefix(2) ?? "en")
    }

    public static var isSwedish: Bool {
        languageCode == "sv"
    }

    /// Shared whole-krona formatter: space-grouped thousands, no decimals
    /// ("70 363"). Every feature formats money through this so views agree.
    public static let krFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.groupingSeparator = " "
        f.maximumFractionDigits = 0
        return f
    }()

    public static func kr(_ value: Int) -> String {
        krFormatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    public static func kr(_ value: Double) -> String {
        krFormatter.string(from: NSNumber(value: value)) ?? "0"
    }
}


#if canImport(SwiftUI)
import SwiftUI

extension View {
    /// `navigationSubtitle` is iOS 26+ only; on older systems this is a
    /// no-op so callers can use it unconditionally with the iOS 17 target.
    @ViewBuilder
    public func navSubtitle(_ text: String) -> some View {
        if #available(iOS 26, *) {
            self.navigationSubtitle(text)
        } else {
            self
        }
    }
}
#endif
