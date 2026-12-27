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
    /// Monthly private savings (positive magnitude), grown with
    /// inflation. Tracked separately from `surplus`: saving is a
    /// transfer, not spending, so it never reduces the surplus.
    public var savings: Int
    /// Sum of `savings` over all years up to and including this one,
    /// in nominal kronor (not inflation-adjusted).
    public var cumulativeSavings: Int

    public init(offset: Int, income: Int, expenses: Int, loanPayment: Double,
                surplus: Int, remainingDebt: Int, cumulativeSurplus: Int,
                savings: Int = 0, cumulativeSavings: Int = 0) {
        self.offset = offset
        self.income = income
        self.expenses = expenses
        self.loanPayment = loanPayment
        self.surplus = surplus
        self.remainingDebt = remainingDebt
        self.cumulativeSurplus = cumulativeSurplus
        self.savings = savings
        self.cumulativeSavings = cumulativeSavings
    }
}

public enum FutureSimulationError: Error, Equatable, Sendable {
    case negativeIncome(Int)
    case negativeExpenses(Int)
    case negativeSavings(Int)
    case incompleteBudget
    case invalidLoanSchedule([Int])
    case missingLoanSchedule([Int])
    case unexpected(String)
}

public enum FutureSimulation {
    /// Projects `horizonYears` future years from the current monthly
    /// income and (loan-excluding) expenses. Loan payments and remaining
    /// debt are taken from `loanSchedule` (keyed by offset from the
    /// current year). Missing inputs and incomplete schedules throw instead
    /// of being silently converted to zero. After an explicit schedule entry
    /// with zero remaining debt, later missing offsets are known to be paid off.
    public static func project(
        monthlyIncome: Int,
        monthlyExpensesExcludingLoans: Int,
        loanSchedule: [Int: EconomyValues.LoanYear],
        assumptions: SimulationAssumptions,
        monthlySavings: Int = 0
    ) throws -> [SimulationYear] {
        guard monthlyIncome >= 0 else { throw FutureSimulationError.negativeIncome(monthlyIncome) }
        guard monthlyExpensesExcludingLoans >= 0 else {
            throw FutureSimulationError.negativeExpenses(monthlyExpensesExcludingLoans)
        }
        guard monthlySavings >= 0 else { throw FutureSimulationError.negativeSavings(monthlySavings) }

        var invalidOffsets: [Int] = []
        for (offset, loan) in loanSchedule where loan.monthlyPayment < 0 || loan.owed < 0 {
            invalidOffsets.append(offset)
        }
        guard invalidOffsets.isEmpty else {
            throw FutureSimulationError.invalidLoanSchedule(invalidOffsets.sorted())
        }

        let a = assumptions.clamped()
        var paidOff = loanSchedule.isEmpty
        var missingOffsets: [Int] = []
        for offset in 0...a.horizonYears {
            if let loan = loanSchedule[offset] {
                paidOff = loan.owed == 0
            } else if !paidOff {
                missingOffsets.append(offset)
            }
        }
        guard missingOffsets.isEmpty else {
            throw FutureSimulationError.missingLoanSchedule(missingOffsets)
        }

        let incomeFactor = 1 + a.salaryGrowth / 100.0
        let expenseFactor = 1 + a.inflation / 100.0
        var years: [SimulationYear] = []
        var income = Double(monthlyIncome)
        var expenses = Double(monthlyExpensesExcludingLoans)
        var savings = Double(monthlySavings)
        var cumulative = 0
        var cumulativeSavings = 0
        for offset in 0...a.horizonYears {
            if offset > 0 {
                income *= incomeFactor
                expenses *= expenseFactor
                savings *= expenseFactor
            }
            let loan = loanSchedule[offset]
            let payment = loan?.monthlyPayment ?? 0
            let surplus = Int((income - expenses - payment).rounded())
            cumulative += surplus
            let yearSavings = Int(savings.rounded())
            cumulativeSavings += yearSavings * 12
            years.append(SimulationYear(
                offset: offset,
                income: Int(income.rounded()),
                expenses: Int(expenses.rounded()),
                loanPayment: payment,
                surplus: surplus,
                remainingDebt: loan?.owed ?? 0,
                cumulativeSurplus: cumulative,
                savings: yearSavings,
                cumulativeSavings: cumulativeSavings))
        }
        return years
    }

    /// The first offset at which the household becomes debt-free, or `nil`
    /// when it starts debt-free or stays in debt through the horizon. `project`
    /// rejects incomplete schedules, so zero debt here cannot come from a missing entry.
    public static func debtFreeOffset(in years: [SimulationYear]) -> Int? {
        guard years.first?.remainingDebt ?? 0 > 0 else { return nil }
        return years.first(where: { $0.offset > 0 && $0.remainingDebt == 0 })?.offset
    }
}
