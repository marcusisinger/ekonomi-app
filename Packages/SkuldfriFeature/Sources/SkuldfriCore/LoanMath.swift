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
    /// Individual loan schedules, when the caller has them. Keeping these
    /// separate lets remaining debt handle old, current, and future loans.
    public var schedules: [[Bill]]?

    public init(bills: [Bill], schedules: [[Bill]]? = nil) {
        self.bills = bills
        self.schedules = schedules
    }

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
        if let schedules {
            return Int(schedules.reduce(0.0) { $0 + Self.remainingDebt(in: $1) })
        }
        // Compatibility path for callers that only have flattened bills.
        // Current loans use offset 0; finished loans contribute nothing;
        // future loans contribute their first scheduled debt.
        guard !bills.isEmpty else { return 0 }
        let current = bills.filter { $0.year == 0 }
        if !current.isEmpty {
            return Int(current.reduce(0.0) { $0 + $1.owed })
        }
        let future = bills.filter { $0.year > 0 }
        guard let firstFutureYear = future.map(\.year).min() else { return 0 }
        return Int(future.filter { $0.year == firstFutureYear }.reduce(0.0) { $0 + $1.owed })
    }

    private static func remainingDebt(in schedule: [Bill]) -> Double {
        guard let first = schedule.min(by: { $0.year < $1.year }),
              let last = schedule.max(by: { $0.year < $1.year }) else { return 0 }
        if last.year < 0 { return 0 }
        if first.year > 0 { return first.owed }
        if let current = schedule.first(where: { $0.year == 0 }) { return current.owed }
        let previous = schedule.filter { $0.year < 0 }.max(by: { $0.year < $1.year })
        return previous?.owed ?? first.owed
    }

    /// One summed bill per year between min and max year.
    public func totalBills() -> [Bill] {
        guard !bills.isEmpty else { return [] }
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
    /// Additional principal paid every month, on top of the scheduled payment.
    /// Zero preserves the original loan schedule.
    public var extraAmortization: Double = 0
    /// Absolute calendar year in which extra amortization starts.
    public var extraAmortizationStartYear: Int?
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
                extraAmortization: Double = 0,
                extraAmortizationStartYear: Int? = nil,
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
        self.extraAmortization = max(0, extraAmortization)
        self.extraAmortizationStartYear = extraAmortizationStartYear
            ?? (self.extraAmortization > 0 ? loanReferenceYear : nil)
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

    /// Remove the optional extra monthly principal payment and its start year.
    public mutating func clearExtraAmortization() {
        extraAmortization = 0
        extraAmortizationStartYear = nil
    }

    // Custom Codable: synthesized decoding rejects old saves that predate
    // `interestByYear` (missing key), so every field decodes with a fallback.
    private enum CodingKeys: String, CodingKey {
        case id, symbol, color, title, annuitet, size, interest, years, extraAmortization,
             extraAmortizationStartYear, deductible, showSchema, includeDownPayment, downPayment, includeRest, restPercent,
             startYear, startMonth, interestByYear
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let decodedExtraAmortization = try c.decodeIfPresent(Double.self, forKey: .extraAmortization) ?? 0
        let decodedExtraAmortizationStartYear = try c.decodeIfPresent(Int.self, forKey: .extraAmortizationStartYear)
        self.init(
            id: try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID(),
            symbol: try c.decodeIfPresent(String.self, forKey: .symbol) ?? CategorySymbols.randomName(),
            color: try c.decodeIfPresent(RGBAColor.self, forKey: .color) ?? RGBAColor(r: 0, g: 0, b: 0, a: 1),
            title: try c.decodeIfPresent(String.self, forKey: .title) ?? "",
            annuitet: try c.decodeIfPresent(Bool.self, forKey: .annuitet) ?? false,
            size: c.contains(.size) ? try c.decodeIfPresent(Int.self, forKey: .size) : 600_000,
            interest: try c.decodeIfPresent(Double.self, forKey: .interest) ?? 2.0,
            years: try c.decodeIfPresent(Int.self, forKey: .years) ?? 25,
            extraAmortization: max(0, decodedExtraAmortization),
            extraAmortizationStartYear: decodedExtraAmortizationStartYear
                ?? (decodedExtraAmortization > 0 ? loanReferenceYear : nil),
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
        try c.encode(extraAmortization, forKey: .extraAmortization)
        try c.encodeIfPresent(extraAmortizationStartYear, forKey: .extraAmortizationStartYear)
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

    /// Builds a contiguous schedule for the simulation, whose horizon is at
    /// most 30 years. Future loans keep their initial debt before they start,
    /// with no payment; scheduled payments are aggregated by offset. A loan
    /// ending with balloon/rest debt keeps that debt after its last bill.
    /// Current payment and remaining-debt totals deliberately remain separate.
    public static func simulationSchedule(
        for loans: [Loan],
        throughOffset: Int = 30
    ) -> [Bill] {
        guard throughOffset >= 0 else { return [] }

        var dues: [Int: Double] = [:]
        var debts: [Int: Double] = [:]
        var hasLoans = false

        func add(year: Int, owed: Double, due: Double = 0) {
            guard year >= 0, year <= throughOffset else { return }
            dues[year] = (dues[year] ?? 0) + due
            debts[year] = (debts[year] ?? 0) + max(0, owed)
            hasLoans = true
        }

        for loan in loans {
            guard loan.years > 0, loan.owed > 0 else { continue }
            let schedule = loan.paybackSchedule
            let lastOffset = loan.start + loan.years - 1

            if loan.start > 0 {
                let lastPrestartYear = min(loan.start - 1, throughOffset)
                for year in 0...lastPrestartYear {
                    add(year: year, owed: Double(loan.owed))
                }
            }

            for bill in schedule where bill.year >= 0 && bill.year <= throughOffset {
                add(
                    year: bill.year,
                    owed: bill.owed,
                    due: bill.due
                )
            }

            if let lastBill = schedule.last, lastBill.owed > 0 {
                let firstRestYear = max(0, lastBill.year + 1)
                if firstRestYear <= throughOffset {
                    for year in firstRestYear...throughOffset {
                        add(year: year, owed: lastBill.owed)
                    }
                }
            } else if lastOffset < 0 {
                // A fully repaid loan is explicitly debt-free now; later
                // missing offsets are then known to be paid off.
                add(year: 0, owed: 0)
            }
        }

        guard hasLoans else { return [] }
        return (0...throughOffset).map { year in
            // Simulation years are monthly averages. Using `due / 12` preserves
            // the actual prorated payment for a partial first calendar year.
            let monthlyPayment = (dues[year] ?? 0) / 12.0
            return Bill(
                owed: debts[year] ?? 0,
                due: dues[year] ?? 0,
                year: year,
                monthlyInterest: 0,
                monthlyMortgage: monthlyPayment
            )
        }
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
        paybackSchedule.reduce(0) { result, bill in
            let monthlyTotal = bill.monthlyInterest + bill.monthlyMortgage
            let fraction: Double
            if extraAmortization > 0, monthlyTotal > 0 {
                // Extra-payment bills contain averages over the months actually
                // paid, so due / annual payment also prorates a short final year.
                fraction = min(1.0, max(0.0, bill.due / (monthlyTotal * 12.0)))
            } else {
                fraction = bill.year == start ? scheduleFractions[0] : 1.0
            }
            return result + bill.monthlyInterest * 12.0 * fraction
        }
    }

    /// Yearly interest deduction benefit (30 % of interest cost, spread over the term).
    public var taxDeductibleMonthly: Double {
        deductible
            ? (annuitet ? totalInterestCost * 0.3 / Double(years) / 12.0 : interestFraction * Double(owed) * 0.3 / 12)
            : 0.0
    }

    private var normalizedStartMonth: Int { min(12, max(1, startMonth)) }

    /// Number of monthly payments represented by the calendar-year schedule.
    private var scheduledMonths: Int {
        guard years > 0 else { return 0 }
        return 12 * years - (normalizedStartMonth - 1)
    }

    private var scheduleFractions: [Double] {
        guard years > 0 else { return [] }
        return (0..<years).map { index in
            index == 0 ? Double(13 - normalizedStartMonth) / 12.0 : 1.0
        }
    }

    private var scheduleRates: [Double] {
        guard years > 0 else { return [] }
        return (0..<years).map { index in
            interestFraction(forYear: loanReferenceYear + start + index)
        }
    }

    /// Solve one constant annuity payment for the whole schedule. The recurrence
    /// includes each year's rate and the partial first year, so rate overrides
    /// and a mid-year start still finish at restOwed rather than leaving a balance.
    private var annuityYearlyPayment: Double {
        guard years > 0 else { return 0 }
        let fractions = scheduleFractions
        let rates = scheduleRates
        var totalGrowth = 1.0
        for index in 0..<years {
            totalGrowth *= 1.0 + rates[index] * fractions[index]
        }

        // paymentWeight = sum(q_i * product of growth factors after year i).
        var paymentWeight = 0.0
        var suffixGrowth = 1.0
        for index in (0..<years).reversed() {
            paymentWeight += fractions[index] * suffixGrowth
            suffixGrowth *= 1.0 + rates[index] * fractions[index]
        }
        guard paymentWeight > 0 else { return 0 }
        return (Double(owed) * totalGrowth - Double(restOwed)) / paymentWeight
    }

    private var flatPrincipalMonthly: Double {
        guard scheduledMonths > 0 else { return 0 }
        return Double(owed - restOwed) / Double(scheduledMonths)
    }

    public var firstYearly: Double {
        // Annualized payment for the first month, before any tax deduction.
        // This keeps the displayed payment and the schedule on the same basis.
        guard let bill = paybackSchedule.first(where: { $0.year == start }) else { return 0 }
        return (bill.monthlyInterest + bill.monthlyMortgage) * 12.0
    }

    public var firstMonthly: Double { (firstYearly / 12.0) - taxDeductibleMonthly }

    /// Full payback schedule, one Bill per year. `owed` is the debt left after
    /// that year's payments; monthly fields remain per-month values even when
    /// the first year's due and debt change are prorated.
    public var paybackSchedule: [Bill] {
        guard years > 0, owed > 0 else { return [] }
        if extraAmortization > 0 {
            return paybackScheduleWithExtraAmortization
        }
        return paybackScheduleWithoutExtraAmortization
    }

    /// Number of monthly payments in the current schedule. A final calendar
    /// year can be partial, so derive months from each bill's payment ratio.
    public var paybackMonths: Int {
        paybackSchedule.reduce(0) { total, bill in
            let monthlyPayment = bill.monthlyInterest + bill.monthlyMortgage
            guard monthlyPayment > 0 else { return total }
            return total + max(0, Int((bill.due / monthlyPayment).rounded()))
        }
    }

    /// Months removed from the payoff schedule by the current extra payment.
    public var monthsSavedByExtraAmortization: Int {
        guard extraAmortization > 0 else { return 0 }
        var baseline = self
        baseline.extraAmortization = 0
        baseline.extraAmortizationStartYear = nil
        return max(0, baseline.paybackMonths - paybackMonths)
    }

    private var paybackScheduleWithoutExtraAmortization: [Bill] {
        let fractions = scheduleFractions
        let rates = scheduleRates
        let yearly = annuitet ? annuityYearlyPayment : 0.0
        let principalMonthly = flatPrincipalMonthly
        var bills: [Bill] = []
        var leftover = Double(owed)

        for index in 0..<years {
            let fraction = fractions[index]
            let year = start + index
            let leftoverBefore = leftover
            let f = rates[index]
            let interestPart = f * leftoverBefore * fraction
            let due: Double
            let monthlyMortgage: Double

            if annuitet {
                due = yearly * fraction
                monthlyMortgage = (yearly - f * leftoverBefore) / 12.0
                leftover = leftoverBefore * (1.0 + f * fraction) - due
            } else {
                // Repay the amount above the balloon over the actual number of
                // scheduled months, so a partial first year does not leave debt.
                let principalPart = principalMonthly * 12.0 * fraction
                due = interestPart + principalPart
                monthlyMortgage = principalMonthly
                leftover = leftoverBefore - principalPart
            }

            if index == years - 1 { leftover = Double(restOwed) }
            bills.append(Bill(owed: leftover,
                              due: due,
                              year: year,
                              monthlyInterest: f * leftoverBefore / 12.0,
                              monthlyMortgage: monthlyMortgage,
                              interestRate: f * 100.0))
        }
        return bills
    }

    /// Simulates the extra monthly principal payment from the current schedule
    /// year onward. Earlier bills remain unchanged, so applying a tip now does
    /// not rewrite the loan's history. The final year can be partial when the
    /// extra payment pays the loan off early.
    private var paybackScheduleWithExtraAmortization: [Bill] {
        let baseline = paybackScheduleWithoutExtraAmortization
        let extraStartOffset = (extraAmortizationStartYear ?? loanReferenceYear) - loanReferenceYear
        let firstExtraYear = max(start, extraStartOffset)
        guard firstExtraYear <= start + years - 1 else { return baseline }
        var bills = baseline.filter { $0.year < firstExtraYear }
        let leftoverAtExtraStart: Double
        if firstExtraYear == start {
            leftoverAtExtraStart = Double(owed)
        } else if let previous = baseline.first(where: { $0.year == firstExtraYear - 1 }) {
            leftoverAtExtraStart = previous.owed
        } else {
            return baseline
        }

        let rates = scheduleRates
        let yearly = annuitet ? annuityYearlyPayment : 0.0
        let principalMonthly = flatPrincipalMonthly
        let target = Double(restOwed)
        var leftover = leftoverAtExtraStart

        for index in (firstExtraYear - start)..<years {
            let year = start + index
            let months = index == 0 ? 13 - normalizedStartMonth : 12
            let rate = rates[index]
            var dueThisYear = 0.0
            var interestThisYear = 0.0
            var principalThisYear = 0.0
            var monthsPaid = 0

            for _ in 0..<months {
                guard leftover > target + 0.0001 else { break }
                // Interest declines with the remaining principal each month.
                let interest = rate * leftover / 12.0
                let principal: Double
                if annuitet {
                    principal = yearly / 12.0 + extraAmortization - interest
                } else {
                    principal = principalMonthly + extraAmortization
                }
                guard principal > 0 else { return baseline }

                let actualPrincipal = min(principal, leftover - target)
                leftover -= actualPrincipal
                if leftover < target { leftover = target }
                dueThisYear += interest + actualPrincipal
                interestThisYear += interest
                principalThisYear += actualPrincipal
                monthsPaid += 1
                if leftover <= target + 0.0001 { break }
            }

            guard monthsPaid > 0 else { break }
            if index == years - 1 { leftover = target }
            bills.append(Bill(
                owed: leftover,
                due: dueThisYear,
                year: year,
                monthlyInterest: interestThisYear / Double(monthsPaid),
                monthlyMortgage: principalThisYear / Double(monthsPaid),
                interestRate: rate * 100.0))
            if leftover <= target + 0.0001 { break }
        }
        return bills
    }

    /// Debt left after the selected calendar year's payments.
    public func owedAtYear(_ year: Int) -> Int {
        Int(round(paybackSchedule.first(where: { $0.year == year })?.owed ?? 0.0))
    }

    public func monthlyAtYear(year: Int) -> Double {
        if year == start { return firstMonthly }
        guard let bill = paybackSchedule.first(where: { $0.year == year }) else { return 0 }
        // Extra-payment schedules can contain a partial final year. Their
        // monthly fields are averages over the months actually paid.
        if extraAmortization > 0 { return bill.monthlyInterest + bill.monthlyMortgage }
        return bill.due / 12.0
    }
}