import Foundation

// Pure loan/amortization math, ported from loan-app. No SwiftUI, no colors/symbols —
// the UI layer adds presentation on top of these models.

precedencegroup PowerPrecedence { higherThan: MultiplicationPrecedence }
infix operator ** : PowerPrecedence
func ** (radix: Double, power: Int) -> Double {
    return pow(radix, Double(power))
}

/// One year of a payback schedule.
public struct Bill: Hashable, Codable, Sendable {
    public var owed: Double        // remaining debt after the year
    public var due: Double         // amount paid during the year
    public var year: Int
    public var monthlyInterest: Double
    public var monthlyMortgage: Double

    public init(owed: Double, due: Double, year: Int, monthlyInterest: Double, monthlyMortgage: Double) {
        self.owed = owed
        self.due = due
        self.year = year
        self.monthlyInterest = monthlyInterest
        self.monthlyMortgage = monthlyMortgage
    }
}

/// Aggregates bills per year (e.g. several loans sharing a cost view).
public struct Cost: Hashable, Codable, Sendable {
    public var bills: [Bill]

    public init(bills: [Bill]) { self.bills = bills }

    public func monthlyInterest(_ year: Int = 1) -> Double {
        bills.filter { $0.year == year }.reduce(0) { $0 + $1.monthlyInterest }
    }

    public func monthlyMortgage(_ year: Int = 1) -> Double {
        bills.filter { $0.year == year }.reduce(0) { $0 + $1.monthlyMortgage }
    }

    public func monthlyTotal(_ year: Int = 1) -> Double {
        monthlyInterest(year) + monthlyMortgage(year)
    }

    public func minYear() -> Int { bills.map(\.year).min() ?? 1 }
    public func maxYear() -> Int { bills.map(\.year).max() ?? 50 }

    /// One summed bill per year between min and max year.
    public func totalBills() -> [Bill] {
        let years = minYear()...maxYear()
        return years.map { year in
            let thisYear = bills.filter { $0.year == year }
            return Bill(
                owed: thisYear.reduce(0) { $0 + $1.owed },
                due: thisYear.reduce(0) { $0 + $1.due },
                year: year,
                monthlyInterest: thisYear.reduce(0) { $0 + $1.monthlyInterest },
                monthlyMortgage: thisYear.reduce(0) { $0 + $1.monthlyMortgage })
        }
    }
}

/// Reference year used to turn an absolute start year into a schedule offset.
/// Tests (and the app at launch) can set this; defaults to the current year.
public var loanReferenceYear: Int = Calendar(identifier: .gregorian).dateComponents([.year], from: .now).year ?? 2024

public struct Loan: Hashable, Codable, Sendable {
    public var title: String = ""
    public var annuitet: Bool = false
    public var size: Int? = 600_000
    public var interest: Double = 2.0          // percent per year
    public var years: Int = 25
    public var deductible: Bool = false        // räntavdrag (interest tax deduction)
    public var includeDownPayment: Bool = false
    public var downPayment: Int = 0            // percent
    public var includeRest: Bool = false       // restskuld / ballong
    public var restPercent: Int = 0
    public var startYear: Int = loanReferenceYear

    public init() {}

    /// Offset from the reference year (0 = starts this year).
    public var start: Int { startYear - loanReferenceYear }

    public var amount: Int { size ?? 0 }

    public var owed: Int {
        var owe = amount
        if includeDownPayment {
            owe -= Int((Double(downPayment) / 100.0) * Double(amount))
        }
        return owe
    }

    public var restOwed: Int {
        if annuitet {
            return includeRest ? Int(round(Double(restPercent) / 100.0 * Double(amount))) : 0
        } else {
            return includeRest ? Int(round(Double(restPercent) / 100.0 * Double(owed))) : 0
        }
    }

    public var interestFraction: Double { interest / 100.0 }

    /// Flat yearly principal repayment (non-annuitet loans).
    public var mortgage: Double { Double(owed - restOwed) / Double(years) }

    public var mortgageFraction: Double { mortgage / Double(owed) }

    public var totalInterestCost: Double {
        paybackSchedule.reduce(0) { $0 + $1.monthlyInterest * 12.0 }
    }

    /// Yearly interest deduction benefit (30 % of interest cost, spread over the term).
    public var taxDeductibleMonthly: Double {
        deductible
            ? (annuitet ? totalInterestCost * 0.3 / Double(years) / 12.0 : interestFraction * Double(owed) * 0.3 / 12)
            : 0.0
    }

    public var firstYearly: Double {
        let f = interestFraction
        if annuitet {
            // Annuity formula; with 0 % interest the yearly payment is just principal/years.
            guard f > 0 else { return mortgage * Double(years) }
            let denominator = (1 + f) ** years - 1
            return (Double(owed) * (1 + f) ** years - Double(restOwed)) * f / denominator
        } else {
            return f * Double(owed) + mortgage
        }
    }

    public var firstMonthly: Double { (firstYearly / 12.0) - taxDeductibleMonthly }

    /// Full payback schedule, one Bill per year.
    public var paybackSchedule: [Bill] {
        var bills: [Bill] = []
        var leftover = Double(owed)
        var yearly = firstYearly

        for year in start...start + years - 1 {
            let interestPart = interestFraction * leftover
            let mortgagePart = yearly - interestPart
            leftover = leftover * (1 + interestFraction) - yearly
            if leftover < 0 { leftover = 0.0 }
            bills.append(Bill(owed: leftover,
                              due: yearly,
                              year: year,
                              monthlyInterest: interestPart / 12.0,
                              monthlyMortgage: mortgagePart / 12.0))
            if !annuitet {
                // Flat loans keep the principal part fixed and let interest shrink.
                yearly = interestFraction * Double(leftover) + mortgage
            }
        }
        return bills
    }

    public func owedAtYear(_ year: Int) -> Int {
        if year == start { return owed }
        return Int(round(paybackSchedule.first(where: { $0.year == year })?.owed ?? 0.0))
    }

    public func monthlyAtYear(year: Int) -> Double {
        if year == start { return firstMonthly }
        return (paybackSchedule.first(where: { $0.year == year })?.due ?? 0.0) / 12.0
    }
}