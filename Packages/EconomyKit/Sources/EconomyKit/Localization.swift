import Foundation

/// NumberFormatter subclass that rounds display values using Swift's
/// away-from-zero tie behavior while leaving parsing untouched.
private final class BudgetItemNumberFormatter: NumberFormatter, @unchecked Sendable {
    override init() {
        super.init()
        numberStyle = .decimal
        groupingSeparator = " "
        maximumFractionDigits = 0
        roundingIncrement = NSNumber(value: 50)
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    override func copy(with zone: NSZone?) -> Any {
        // Foundation can otherwise return a plain NumberFormatter on Linux,
        // losing this subclass's away-from-zero rounding behavior.
        let formatter = BudgetItemNumberFormatter()
        formatter.numberStyle = numberStyle
        formatter.locale = locale
        formatter.groupingSeparator = groupingSeparator
        formatter.decimalSeparator = decimalSeparator
        formatter.minimumFractionDigits = minimumFractionDigits
        formatter.maximumFractionDigits = maximumFractionDigits
        formatter.roundingIncrement = roundingIncrement
        formatter.roundingBehavior = roundingBehavior
        formatter.usesGroupingSeparator = usesGroupingSeparator
        return formatter
    }

    override func string(from number: NSNumber) -> String? {
        let increment = roundingIncrement?.intValue ?? 50
        let value = number.intValue
        let rounded = Int((Double(value) / Double(increment)).rounded() * Double(increment))
        return EconomyLocale.kr(rounded)
    }

    /// UIKit's TextField can use stringForObjectValue: directly instead of
    /// calling string(from:). Route both paths through the same rounding.
    override func string(for obj: Any?) -> String? {
        guard let number = obj as? NSNumber else { return super.string(for: obj) }
        return string(from: number)
    }
}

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
    private static func makeBudgetItemFormatter(increment: Int) -> NumberFormatter {
        let formatter = BudgetItemNumberFormatter()
        formatter.roundingIncrement = NSNumber(value: increment)
        return formatter
    }

    public static let roundedBudgetItemFormatter = makeBudgetItemFormatter(increment: 50)
    public static let roundedBudgetItemFormatter10 = makeBudgetItemFormatter(increment: 10)
    public static let roundedBudgetItemFormatter100 = makeBudgetItemFormatter(increment: 100)
    public static let roundedBudgetItemFormatter500 = makeBudgetItemFormatter(increment: 500)
    public static let roundedBudgetItemFormatter1000 = makeBudgetItemFormatter(increment: 1000)
    // Source compatibility for the earlier large-amount formatter name.
    public static let roundedBudgetItemFormatter5000 = roundedBudgetItemFormatter1000

    public static func kr(_ value: Int) -> String {
        krFormatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    public static func kr(_ value: Double) -> String {
        krFormatter.string(from: NSNumber(value: value)) ?? "0"
    }

    private static func roundedToNearest(_ value: Int, increment: Int) -> Int {
        Int((Double(value) / Double(increment)).rounded() * Double(increment))
    }

    /// Round an amount to the nearest 50 kr without changing the underlying
    /// budget or loan calculation.
    public static func roundedToNearest50(_ value: Int) -> Int {
        roundedToNearest(value, increment: 50)
    }

    public static func roundedToNearest10(_ value: Int) -> Int {
        roundedToNearest(value, increment: 10)
    }

    private static func roundingIncrement(for value: Int) -> Int {
        let magnitude = value.magnitude
        if magnitude < 1_000 { return 10 }
        if magnitude < 10_000 { return 100 }
        return 1_000
    }

    /// Round using the confirmed magnitude-based rule: below 1 000 kr uses
    /// 10 kr increments, 1 000...9 999 kr uses 100 kr, and 10 000 kr or more
    /// uses 1 000 kr. Range selection uses absolute value.
    public static func roundedForDisplay(_ value: Int) -> Int {
        roundedToNearest(value, increment: roundingIncrement(for: value))
    }

    /// Budget amounts use the same display preference as Home. Stored
    /// subcategory values remain exact; only presented values change.
    public static func budgetAmount(_ value: Int, rounded: Bool) -> Int {
        rounded ? roundedForDisplay(value) : value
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

    public static func budgetItemFormatter(for value: Int, rounded: Bool) -> NumberFormatter {
        guard rounded else { return krFormatter }
        switch roundingIncrement(for: value) {
        case 10: return roundedBudgetItemFormatter10
        case 100: return roundedBudgetItemFormatter100
        default: return roundedBudgetItemFormatter1000
        }
    }

    public static func budgetItemFormatter(for value: Int) -> NumberFormatter {
        budgetItemFormatter(for: value, rounded: EconomyStore.shared.values.roundHomeAmounts)
    }

    /// Home overview amounts are approximate; the approximation marker keeps
    /// them distinct from exact figures in Budget and Loans.
    public static func approximateKr(_ value: Int) -> String {
        "≈ \(kr(roundedForDisplay(value)))"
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
        let amount = rounded ? roundedForDisplay(value) : value
        let prefix = rounded ? "≈ " : ""
        guard abbreviated else {
            let formatted = kr(amount).replacingOccurrences(of: "-", with: "−")
            return "\(prefix)\(formatted) \(suffix)"
        }

        let thousands = Double(amount) / 1_000
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: swedish ? "sv_SE" : "en_US")
        // Rounded increments below 1 000 kr can be fractions of a thousand,
        // so compact form keeps enough decimal places for the remainder.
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
