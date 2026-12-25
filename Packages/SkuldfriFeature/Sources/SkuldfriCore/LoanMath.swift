import Foundation
import EconomyKit

// Pure loan/amortization math, ported from loan-app. No SwiftUI, no colors/symbols —
// the UI layer adds presentation on top of these models.

precedencegroup PowerPrecedence { higherThan: MultiplicationPrecedence }
infix operator ** : PowerPrecedence
func ** (radix: Double, power: Int) -> Double {
    return pow(radix, Double(power))
}

/// Stored color of a loan (ported from loan-app's RGBAColor).
public struct RGBAColor: Codable, Hashable, Sendable {
    public var r: CGFloat
    public var g: CGFloat
    public var b: CGFloat
    public var a: CGFloat

    public init(r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat) {
        self.r = r; self.g = g; self.b = b; self.a = a
    }
}

/// One year of a payback schedule.
public struct Bill: Hashable, Codable, Sendable, Identifiable {
    public var id = UUID()
    public var owed: Double        // remaining debt after the year
    public var due: Double         // amount paid during the year
    public var year: Int
    public var monthlyInterest: Double
    public var monthlyMortgage: Double
    /// Interest rate (percent) applied for this year, when known.
    /// `nil` for aggregated bills whose loans used different rates.
    public var interestRate: Double? = nil

    public init(owed: Double, due: Double, year: Int, monthlyInterest: Double, monthlyMortgage: Double, interestRate: Double? = nil) {
        self.owed = owed
        self.due = due
        self.year = year
        self.monthlyInterest = monthlyInterest
        self.monthlyMortgage = monthlyMortgage
        self.interestRate = interestRate
    }

    public static var example = Bill(owed: 10_000, due: 1000, year: 1, monthlyInterest: 100, monthlyMortgage: 200)
}

/// Aggregates bills per year (e.g. several loans sharing a cost view).
public struct Cost: Hashable, Codable, Sendable, Identifiable {
    public var id = UUID()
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

    // Original loan-app names, kept so the ported views read like the source.
    public func getMonthlyInterest(_ year: Int = 1) -> Double { monthlyInterest(year) }
    public func getMonthlyMortgage(_ year: Int = 1) -> Double { monthlyMortgage(year) }
    public func getMonthlyTotal(_ year: Int = 1) -> Double { monthlyTotal(year) }
    public func getMinYear() -> Int { minYear() }
    public func getMaxYear() -> Int { maxYear() }
    public func getTotalBill() -> [Bill] { totalBills() }

    /// Total remaining debt across all loans, taken from the current year
    /// (offset 0). Clamped to the schedule when the current year falls
    /// outside it: a loan that has not started yet reports its first year,
    /// and one that has run its course reports its last year (owed 0).
    public func remainingDebt() -> Int {
        guard let firstYear = bills.map(\.year).min(),
              let lastYear = bills.map(\.year).max() else { return 0 }
        let year = min(max(0, firstYear), lastYear)
        return Int(bills.filter { $0.year == year }.reduce(0) { $0 + $1.owed })
    }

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
                monthlyMortgage: thisYear.reduce(0) { $0 + $1.monthlyMortgage },
                interestRate: uniformInterestRate(of: thisYear))
        }
    }

    /// The shared rate, or `nil` when loans disagree (or none is recorded).
    private func uniformInterestRate(of bills: [Bill]) -> Double? {
        guard let first = bills.first?.interestRate,
              bills.allSatisfy({ $0.interestRate == first }) else { return nil }
        return first
    }
}

/// A single point on the yearly cost chart.
public struct PlotPoint: Identifiable, Hashable, Sendable {
    public var id = UUID()
    public let x: Int
    public let y: Double

    public init(x: Int, y: Double) {
        self.x = x
        self.y = y
    }
}

public extension Cost {
    /// Interest and mortgage per year, labelled for the chart.
    public func getPlotPoints() -> [(String, [PlotPoint])] {
        let sortedBills = bills.sorted { $0.year < $1.year }
        let minYear = sortedBills.first?.year ?? 0
        let maxYear = sortedBills.last?.year ?? 50
        var pointsInterest: [PlotPoint] = []
        var pointsMortgage: [PlotPoint] = []
        for year in minYear...maxYear {
            pointsInterest.append(PlotPoint(x: year, y: monthlyInterest(year)))
            pointsMortgage.append(PlotPoint(x: year, y: monthlyMortgage(year)))
        }
        return [(type: EconomyLocale.isSwedish ? "ränta" : "interest", data: pointsInterest),
                (type: EconomyLocale.isSwedish ? "amortering" : "mortgage", data: pointsMortgage)]
    }
}

/// Reference year used to turn an absolute start year into a schedule offset.
/// Tests (and the app at launch) can set this; defaults to the current year.
public var loanReferenceYear: Int = Calendar(identifier: .gregorian).dateComponents([.year], from: .now).year ?? 2024

public struct Loan: Hashable, Codable, Sendable, Identifiable {
    public var id = UUID()
    public var symbol: String = CategorySymbols.randomName()
    public var color: RGBAColor = RGBAColor(r: 0, g: 0, b: 0, a: 1)
    public var title: String = ""
    public var annuitet: Bool = false
    public var size: Int? = 600_000 {
        didSet {
            // Minimum-term rules: a home-sized loan should not start life
            // at a one-year term (which makes the monthly cost absurd
            // before the user adjusts anything). Raise only — never
            // shrink a term the user picked by hand.
            if let size = size {
                if size == 0 { years = 1 }
                if size >= 100_000, years < 3 { years = 3 }
                if size >= 500_000, years < 10 { years = 10 }
                if size >= 1_000_000, years < 50 {
                    years = 50
                    if !includeDownPayment {
                        includeDownPayment = true
                        downPayment = 10
                    }
                }
            } else {
                years = 1
            }
        }
    }
    public var interest: Double = 2.0          // percent per year
    public var years: Int = 25
    public var deductible: Bool = false        // räntavdrag (interest tax deduction)
    public var showSchema: Bool = false
    public var includeDownPayment: Bool = false
    public var downPayment: Int = 0            // percent
    public var includeRest: Bool = false       // restskuld / ballong
    public var restPercent: Int = 0
    public var startYear: Int = loanReferenceYear
    /// Month (1–12) the loan started; the first schedule year is prorated
    /// to the remaining months of that year.
    public var startMonth: Int = 1
    /// Per-calendar-year interest overrides (absolute year -> percent).
    /// Years not listed use the base `interest` rate.
    public var interestByYear: [Int: Double] = [:]

    public init(id: UUID = UUID(),
                symbol: String = CategorySymbols.randomName(),
                color: RGBAColor = RGBAColor(r: 0, g: 0, b: 0, a: 1),
                title: String = "",
                annuitet: Bool = false,
                size: Int? = 600_000,
                interest: Double = 2.0,
                years: Int = 25,
                deductible: Bool = false,
                showSchema: Bool = false,
                includeDownPayment: Bool = false,
                downPayment: Int = 0,
                includeRest: Bool = false,
                restPercent: Int = 0,
                startYear: Int = loanReferenceYear,
                startMonth: Int = 1,
                interestByYear: [Int: Double] = [:]) {
        self.id = id
        self.symbol = symbol
        self.color = color
        self.title = title
        self.annuitet = annuitet
        self.size = size
        self.interest = interest
        self.years = years
        self.deductible = deductible
        self.showSchema = showSchema
        self.includeDownPayment = includeDownPayment
        self.downPayment = downPayment
        self.includeRest = includeRest
        self.restPercent = restPercent
        self.startYear = startYear
        self.startMonth = startMonth
        self.interestByYear = interestByYear
    }

    // Custom Codable: synthesized decoding rejects old saves that predate
    // `interestByYear` (missing key), so every field decodes with a fallback.
    private enum CodingKeys: String, CodingKey {
        case id, symbol, color, title, annuitet, size, interest, years, deductible,
             showSchema, includeDownPayment, downPayment, includeRest, restPercent,
             startYear, startMonth, interestByYear
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID(),
            symbol: try c.decodeIfPresent(String.self, forKey: .symbol) ?? CategorySymbols.randomName(),
            color: try c.decodeIfPresent(RGBAColor.self, forKey: .color) ?? RGBAColor(r: 0, g: 0, b: 0, a: 1),
            title: try c.decodeIfPresent(String.self, forKey: .title) ?? "",
            annuitet: try c.decodeIfPresent(Bool.self, forKey: .annuitet) ?? false,
            size: c.contains(.size) ? try c.decodeIfPresent(Int.self, forKey: .size) : 600_000,
            interest: try c.decodeIfPresent(Double.self, forKey: .interest) ?? 2.0,
            years: try c.decodeIfPresent(Int.self, forKey: .years) ?? 25,
            deductible: try c.decodeIfPresent(Bool.self, forKey: .deductible) ?? false,
            showSchema: try c.decodeIfPresent(Bool.self, forKey: .showSchema) ?? false,
            includeDownPayment: try c.decodeIfPresent(Bool.self, forKey: .includeDownPayment) ?? false,
            downPayment: try c.decodeIfPresent(Int.self, forKey: .downPayment) ?? 0,
            includeRest: try c.decodeIfPresent(Bool.self, forKey: .includeRest) ?? false,
            restPercent: try c.decodeIfPresent(Int.self, forKey: .restPercent) ?? 0,
            startYear: try c.decodeIfPresent(Int.self, forKey: .startYear) ?? loanReferenceYear,
            startMonth: try c.decodeIfPresent(Int.self, forKey: .startMonth) ?? 1,
            interestByYear: try c.decodeIfPresent([Int: Double].self, forKey: .interestByYear) ?? [:]
        )
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(symbol, forKey: .symbol)
        try c.encode(color, forKey: .color)
        try c.encode(title, forKey: .title)
        try c.encode(annuitet, forKey: .annuitet)
        try c.encodeIfPresent(size, forKey: .size)
        try c.encode(interest, forKey: .interest)
        try c.encode(years, forKey: .years)
        try c.encode(deductible, forKey: .deductible)
        try c.encode(showSchema, forKey: .showSchema)
        try c.encode(includeDownPayment, forKey: .includeDownPayment)
        try c.encode(downPayment, forKey: .downPayment)
        try c.encode(includeRest, forKey: .includeRest)
        try c.encode(restPercent, forKey: .restPercent)
        try c.encode(startYear, forKey: .startYear)
        try c.encode(startMonth, forKey: .startMonth)
        if !interestByYear.isEmpty {
            try c.encode(interestByYear, forKey: .interestByYear)
        }
    }

    /// Placeholder loan used by bindings when a loan was removed.
    public static let delete = Loan(symbol: "trash")

    /// Example loan used in previews and the symbol picker preview.
    public static var example = Loan(
        symbol: "house.fill",
        title: "Hem",
        size: 3_600_000,
        interest: 1.19,
        years: 50
    )

    /// Demo loans for the `-EkSeed` screenshot/demo flow. Fixed UUIDs so the
    /// app-level seed and the Lån tab publish identical `LoanPayment` ids —
    /// Budget rows linked to a loan stay linked no matter which tab loads first.
    public static var demoLoans: [Loan] {
        [
            Loan(id: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
                 symbol: "house.fill", title: "Bostadslån",
                 size: 1_800_000, interest: 2.9, years: 40, deductible: true),
            Loan(id: UUID(uuidString: "22222222-2222-2222-2222-222222222222")!,
                 symbol: "car.fill", title: "Billån",
                 size: 180_000, interest: 6.9, years: 5),
            Loan(id: UUID(uuidString: "33333333-3333-3333-3333-333333333333")!,
                 symbol: "creditcard.fill", title: "Kontokredit",
                 size: 25_000, interest: 18, years: 3),
        ]
    }

    /// The `LoanPayment` this loan publishes to `EconomyValues`, or `nil`
    /// when it has no monthly payment. Single derivation used by both the
    /// Lån tab and the app-level demo seed.
    ///
    /// Uses the *current* year's bill (offset 0), the same numbers the Lån
    /// tab shows for this year — not the start year's. The start year's
    /// split is misleading: `interestByYear` overrides make it an old,
    /// often much lower bound rate, and annuity splits drift every year.
    /// Monthly amounts in a bill are per-month values (only the yearly
    /// totals are prorated for a mid-year start), so they are used as-is.
    public static func loanPayment(for loan: Loan) -> EconomyValues.LoanPayment? {
        guard let size = loan.size, size > 0 else { return nil }
        let lastOffset = loan.start + loan.years - 1
        // A loan whose term ended before this year is fully repaid: publish
        // nothing instead of resurrecting its last year's payment.
        guard lastOffset >= 0 else { return nil }
        let year = max(0, loan.start)
        guard let bill = loan.paybackSchedule.first(where: { $0.year == year }) else { return nil }
        let interest = bill.monthlyInterest
        let mortgage = bill.monthlyMortgage
        let monthly = interest + mortgage
        guard monthly > 0 else { return nil }
        return EconomyValues.LoanPayment(
            id: loan.id,
            title: loan.title.isEmpty ? "Lån" : loan.title,
            monthly: monthly,
            monthlyInterest: interest,
            monthlyMortgage: mortgage)
    }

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

    /// Effective interest rate (percent) for a calendar year, falling back
    /// to the base rate when no override was set for that year.
    public func interest(forYear absoluteYear: Int) -> Double {
        interestByYear[absoluteYear] ?? interest
    }

    public func interestFraction(forYear absoluteYear: Int) -> Double {
        interest(forYear: absoluteYear) / 100.0
    }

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
            // Annuity loans keep a constant total payment (set from the base
            // rate); per-year rates only change the interest/principal split.
            // Flat loans recompute the yearly payment with next year's rate.
            // The first year is prorated when the loan starts mid-year.
            let fraction = year == start ? Double(13 - startMonth) / 12.0 : 1.0
            let leftoverBefore = leftover
            let f = interestFraction(forYear: loanReferenceYear + year)
            let interestPart = f * leftover * fraction
            let mortgagePart = (yearly - f * leftover) * fraction
            leftover = leftover * (1 + f * fraction) - yearly * fraction
            if leftover < 0 { leftover = 0.0 }
            // Monthly amounts stay the per-month payment; only the yearly
            // totals (due, leftover) are prorated for a partial first year.
            bills.append(Bill(owed: leftover,
                              due: yearly * fraction,
                              year: year,
                              monthlyInterest: f * leftoverBefore / 12.0,
                              monthlyMortgage: (yearly - f * leftoverBefore) / 12.0,
                              interestRate: f * 100.0))
            if !annuitet {
                yearly = interestFraction(forYear: loanReferenceYear + year + 1) * Double(leftover) + mortgage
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