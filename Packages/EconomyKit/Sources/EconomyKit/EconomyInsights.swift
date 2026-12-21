import Foundation

/// Pure helpers shared across features. No SwiftUI, fully testable on Linux.

/// The amount a linked budget row should show for `source`, or nil when the
/// source has no published value yet.
public func linkedAmount(for source: BudgetRowSource, in values: EconomyValues) -> Int? {
    linkedAmount(for: source, loanID: nil, in: values)
}

/// Like `linkedAmount(for:in:)`, but for a `.loan` row tied to one specific
/// loan (`loanID`): returns that loan's payment. Rows without a loanID fall
/// back to the aggregate (legacy rows linked before per-loan linking).
public func linkedAmount(for source: BudgetRowSource, loanID: UUID?, in values: EconomyValues) -> Int? {
    switch source {
    case .salary:
        return values.netSalaryMonthly
    case .loan:
        if let loanID, let payment = values.loanPayments.first(where: { $0.id == loanID }) {
            return Int(payment.monthly.rounded())
        }
        return values.loanPaymentMonthly.map { Int($0.rounded()) }
    case .parentalLeave:
        return values.parentalLeaveMonthly
    }
}

/// Like `linkedAmount(for:loanID:in:)`, but for a `.parentalLeave` row tied
/// to one household member (`memberID`): returns that person's benefit.
/// Rows without a memberID fall back to the aggregate.
/// For a `.loan` row with `part` set, returns only that part of the loan's
/// first-year payment (interest or principal) instead of the total.
public func linkedAmount(for source: BudgetRowSource, loanID: UUID?, memberID: UUID?, part: BudgetRowPart? = nil, in values: EconomyValues) -> Int? {
    if source == .parentalLeave, let memberID,
       let benefit = values.parentalLeaveByPerson.first(where: { $0.id == memberID }) {
        return benefit.monthly
    }
    if source == .loan, let loanID, let payment = values.loanPayments.first(where: { $0.id == loanID }) {
        switch part {
        case .interest: return Int(payment.monthlyInterest.rounded())
        case .mortgage: return Int(payment.monthlyMortgage.rounded())
        case nil: return Int(payment.monthly.rounded())
        }
    }
    return linkedAmount(for: source, loanID: loanID, in: values)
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