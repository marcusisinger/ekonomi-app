import Foundation

/// The benefit of one extra monthly amortization scenario.
/// All amounts are rounded to whole kronor for display.
public struct AmortizationImpact: Equatable, Sendable {
    public let extraMonthly: Int
    public let interestSaved: Int
    /// Largest reduction in payoff time among the affected loans.
    public let monthsSaved: Int

    public init(extraMonthly: Int, interestSaved: Int, monthsSaved: Int) {
        self.extraMonthly = extraMonthly
        self.interestSaved = interestSaved
        self.monthsSaved = monthsSaved
    }
}

/// A pure, UI-independent description of the remaining amortization schedule.
/// SkuldfriCore builds these profiles from its `Loan` schedules. Keeping the
/// profile in EconomyKit lets Budget, Loans, and Home share the suggestion
/// without creating a dependency cycle.
public struct LoanAmortizationProfile: Equatable, Sendable {
    /// Debt at the beginning of the first remaining payment period.
    public let remainingDebt: Double
    /// Current total monthly payment, including interest and principal.
    public let monthlyPayment: Double
    /// Current monthly principal payment. Used to allocate extra payments for
    /// flat loans and to distribute the scenario across multiple loans.
    public let monthlyPrincipal: Double
    /// Annual interest rate as a decimal (for example, 0.03 for 3% APR).
    /// One entry per remaining schedule year, including rate overrides.
    public let annualInterestRates: [Double]
    /// Number of payments in each corresponding schedule year. The first can
    /// be partial when a loan started mid-year; later years normally have 12.
    public let monthsInYear: [Int]
    /// Debt left after the scheduled term. Normally zero; a balloon loan stops
    /// when this amount is reached.
    public let balloonDebt: Double
    /// Whether the original payment is an annuity (constant total payment).
    public let annuity: Bool

    public init(
        remainingDebt: Double,
        monthlyPayment: Double,
        monthlyPrincipal: Double,
        annualInterestRates: [Double],
        monthsInYear: [Int],
        balloonDebt: Double = 0,
        annuity: Bool = false
    ) {
        self.remainingDebt = remainingDebt
        self.monthlyPayment = monthlyPayment
        self.monthlyPrincipal = monthlyPrincipal
        self.annualInterestRates = annualInterestRates
        self.monthsInYear = monthsInYear
        self.balloonDebt = balloonDebt
        self.annuity = annuity
    }
}
