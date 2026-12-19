import Foundation

/// Pure helpers shared across features. No SwiftUI, fully testable on Linux.

/// The amount a linked budget row should show for `source`, or nil when the
/// source has no published value yet.
public func linkedAmount(for source: BudgetRowSource, in values: EconomyValues) -> Int? {
    switch source {
    case .salary:
        return values.netSalaryMonthly
    case .loan:
        return values.loanPaymentMonthly.map { Int($0.rounded()) }
    case .parentalLeave:
        return values.parentalLeaveMonthly
    }
}

/// Monthly loan payment as a whole percent of net salary.
/// Returns nil when the salary is unknown or zero — the UI hides the line then.
/// Values above 100 % are returned unchanged (shown, not clamped).
public func percentOfNetSalary(paymentMonthly: Double, netSalaryMonthly: Int?) -> Int? {
    guard let salary = netSalaryMonthly, salary > 0 else { return nil }
    return Int((paymentMonthly / Double(salary) * 100).rounded())
}

/// A "you have surplus — consider extra amortization" suggestion.
public struct SurplusSuggestion: Equatable, Sendable {
    /// The positive budget balance in kr.
    public let amount: Int
    /// The monthly loan payment that makes extra amortization relevant.
    public let loanPaymentMonthly: Double

    public init(amount: Int, loanPaymentMonthly: Double) {
        self.amount = amount
        self.loanPaymentMonthly = loanPaymentMonthly
    }
}

/// Non-nil only when the budget has a positive balance and there is a loan to amortize.
public func surplusSuggestion(balance: Int?, loanPaymentMonthly: Double?) -> SurplusSuggestion? {
    guard let balance, balance > 0, let payment = loanPaymentMonthly, payment > 0 else {
        return nil
    }
    return SurplusSuggestion(amount: balance, loanPaymentMonthly: payment)
}