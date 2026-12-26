import Foundation

/// Assumptions for the Hem future simulation. Rates are percent per year;
/// the horizon counts future years, so `horizonYears: 10` projects the
/// current year plus ten years ahead.
public struct SimulationAssumptions: Codable, Equatable, Sendable {
    public var salaryGrowth: Double
    public var inflation: Double
    public var horizonYears: Int

    public init(salaryGrowth: Double = 2.5, inflation: Double = 2.0, horizonYears: Int = 10) {
        self.salaryGrowth = salaryGrowth
        self.inflation = inflation
        self.horizonYears = horizonYears
    }

    /// The same assumptions with values clamped to the ranges the UI offers.
    public func clamped() -> SimulationAssumptions {
        SimulationAssumptions(
            salaryGrowth: min(max(salaryGrowth, -5), 10),
            inflation: min(max(inflation, -2), 10),
            horizonYears: min(max(horizonYears, 1), 30))
    }
}

/// One year of a future simulation. `offset` 0 is the current year, with
/// the base values used as-is; each later year compounds growth and
/// inflation once more. Expenses exclude loan payments, which come from
/// the real payback schedule instead of growing with inflation.
public struct SimulationYear: Equatable, Sendable, Identifiable {
    public var id: Int { offset }
    public var offset: Int
    public var income: Int
    public var expenses: Int        // positive magnitude, excluding loans
    public var loanPayment: Double  // monthly, from the loan schedule
    public var surplus: Int         // income - expenses - loan payment
    public var remainingDebt: Int   // end-of-year debt, from the schedule
    public var cumulativeSurplus: Int

    public init(offset: Int, income: Int, expenses: Int, loanPayment: Double,
                surplus: Int, remainingDebt: Int, cumulativeSurplus: Int) {
        self.offset = offset
        self.income = income
        self.expenses = expenses
        self.loanPayment = loanPayment
        self.surplus = surplus
        self.remainingDebt = remainingDebt
        self.cumulativeSurplus = cumulativeSurplus
    }
}

public enum FutureSimulation {
    /// Projects `horizonYears` future years from the current monthly
    /// income and (loan-excluding) expenses. Loan payments and remaining
    /// debt are taken from `loanSchedule` (keyed by offset from the
    /// current year); offsets missing from the schedule have no payment
    /// and no debt.
    public static func project(
        monthlyIncome: Int,
        monthlyExpensesExcludingLoans: Int,
        loanSchedule: [Int: EconomyValues.LoanYear],
        assumptions: SimulationAssumptions
    ) -> [SimulationYear] {
        let a = assumptions.clamped()
        let incomeFactor = 1 + a.salaryGrowth / 100.0
        let expenseFactor = 1 + a.inflation / 100.0
        var years: [SimulationYear] = []
        var income = Double(max(monthlyIncome, 0))
        var expenses = Double(max(monthlyExpensesExcludingLoans, 0))
        var cumulative = 0
        for offset in 0...a.horizonYears {
            if offset > 0 {
                income *= incomeFactor
                expenses *= expenseFactor
            }
            let loan = loanSchedule[offset]
            let payment = loan?.monthlyPayment ?? 0
            let surplus = Int((income - expenses - payment).rounded())
            cumulative += surplus
            years.append(SimulationYear(
                offset: offset,
                income: Int(income.rounded()),
                expenses: Int(expenses.rounded()),
                loanPayment: payment,
                surplus: surplus,
                remainingDebt: loan?.owed ?? 0,
                cumulativeSurplus: cumulative))
        }
        return years
    }

    /// The first offset at which the household becomes debt-free, or `nil`
    /// when it starts debt-free or stays in debt through the horizon.
    public static func debtFreeOffset(in years: [SimulationYear]) -> Int? {
        guard years.first?.remainingDebt ?? 0 > 0 else { return nil }
        return years.first(where: { $0.offset > 0 && $0.remainingDebt == 0 })?.offset
    }
}
