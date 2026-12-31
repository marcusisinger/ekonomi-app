import Foundation

/// Locale helpers shared across features (ported from loan-app).
public enum EconomyLocale {
    public static var languageCode: String {
        EconomyStore.shared.values.languageCode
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

    /// Round an overview amount to the nearest 1 000 kr without changing
    /// the underlying budget or loan calculation.
    public static func roundedToThousand(_ value: Int) -> Int {
        Int((Double(value) / 1_000).rounded() * 1_000)
    }

    /// Home overview amounts are approximate; the approximation marker keeps
    /// them distinct from exact figures in Budget and Loans.
    public static func approximateKr(_ value: Int) -> String {
        "≈ \(kr(roundedToThousand(value)))"
    }

    public static func approximateKr(_ value: Double) -> String {
        approximateKr(Int(value.rounded()))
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
