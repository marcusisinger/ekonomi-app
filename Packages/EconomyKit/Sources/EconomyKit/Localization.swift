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

    /// Presentation-only formatter for editable Budget items. The TextField
    /// binding still receives the parsed exact integer, not the rounded display.
    public static let roundedBudgetItemFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.groupingSeparator = " "
        f.maximumFractionDigits = 0
        f.roundingIncrement = 50
        return f
    }()

    public static func kr(_ value: Int) -> String {
        krFormatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    public static func kr(_ value: Double) -> String {
        krFormatter.string(from: NSNumber(value: value)) ?? "0"
    }

    /// Round an overview amount to the nearest 50 kr without changing
    /// the underlying budget or loan calculation.
    public static func roundedToNearest50(_ value: Int) -> Int {
        Int((Double(value) / 50).rounded() * 50)
    }

    /// Budget amounts use the same display preference as Home. Stored
    /// subcategory values remain exact; only presented values change.
    public static func budgetAmount(_ value: Int, rounded: Bool) -> Int {
        rounded ? roundedToNearest50(value) : value
    }

    public static func budgetAmount(_ value: Int) -> Int {
        budgetAmount(value, rounded: EconomyStore.shared.values.roundHomeAmounts)
    }

    public static func budgetKr(_ value: Int, rounded: Bool) -> String {
        kr(budgetAmount(value, rounded: rounded))
    }

    public static func budgetKr(_ value: Int) -> String {
        budgetKr(value, rounded: EconomyStore.shared.values.roundHomeAmounts)
    }

    public static var budgetItemFormatter: NumberFormatter {
        EconomyStore.shared.values.roundHomeAmounts ? roundedBudgetItemFormatter : krFormatter
    }

    /// Home overview amounts are approximate; the approximation marker keeps
    /// them distinct from exact figures in Budget and Loans.
    public static func approximateKr(_ value: Int) -> String {
        "≈ \(kr(roundedToNearest50(value)))"
    }

    public static func approximateKr(_ value: Double) -> String {
        approximateKr(Int(value.rounded()))
    }

    /// Format a Home amount using the shared display preferences. Keeping the
    /// currency unit in this helper avoids "1 tkr kr" when compact form is on.
    public static func overviewAmount(
        _ value: Int,
        rounded: Bool,
        abbreviated: Bool,
        swedish: Bool,
        suffix: String = "kr"
    ) -> String {
        let amount = rounded ? roundedToNearest50(value) : value
        let prefix = rounded ? "≈ " : ""
        guard abbreviated else {
            let formatted = kr(amount).replacingOccurrences(of: "-", with: "−")
            return "\(prefix)\(formatted) \(suffix)"
        }

        let thousands = Double(amount) / 1_000
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: swedish ? "sv_SE" : "en_US")
        // A rounded 50 kr increment is 0.05 tkr, so compact form needs
        // two decimal places instead of hiding the remainder.
        formatter.maximumFractionDigits = rounded ? 2 : 3
        formatter.groupingSeparator = " "
        let number = (formatter.string(from: NSNumber(value: thousands)) ?? kr(amount))
            .replacingOccurrences(of: "-", with: "−")
        if swedish {
            return "\(prefix)\(number) \(suffix.replacingOccurrences(of: "kr", with: "tkr"))"
        }
        if suffix == "kr" {
            return "\(prefix)\(number)k kr"
        }
        return "\(prefix)\(number)\(suffix.replacingOccurrences(of: "kr", with: "k kr"))"
    }

    public static func overviewAmount(_ value: Int, suffix: String = "kr") -> String {
        let values = EconomyStore.shared.values
        return overviewAmount(
            value,
            rounded: values.roundHomeAmounts,
            abbreviated: values.abbreviateHomeAmounts,
            swedish: isSwedish,
            suffix: suffix
        )
    }

    public static func overviewAmount(_ value: Double, suffix: String = "kr") -> String {
        overviewAmount(Int(value.rounded()), suffix: suffix)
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
