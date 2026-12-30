import XCTest
@testable import SkuldfriCore

final class LoanMathTests: XCTestCase {
    override func setUp() {
        super.setUp()
        loanReferenceYear = 2024
    }

    private func makeLoan(annuitet: Bool = false) -> Loan {
        var loan = Loan()
        loan.size = 1_000_000
        loan.interest = 0
        loan.years = 25
        loan.startYear = 2024
        loan.annuitet = annuitet
        // Setting size >= 1M triggers the minimum-term rule in the
        // size didSet (years = 50, 10 % down payment). Undo it explicitly so
        // these tests exercise a plain 1M / 25-year loan with no down payment.
        loan.includeDownPayment = false
        loan.downPayment = 0
        return loan
    }

    func testFlatLoanZeroInterest() {
        let loan = makeLoan()
        XCTAssertEqual(loan.mortgage, 40_000)          // 1 000 000 / 25
        XCTAssertEqual(loan.firstMonthly, 40_000 / 12, accuracy: 0.001)
        let schedule = loan.paybackSchedule
        XCTAssertEqual(schedule.count, 25)
        XCTAssertEqual(loan.owedAtYear(0), 960_000) // debt after the first year's payments
        XCTAssertEqual(loan.owedAtYear(24), 0)         // fully paid in the last year
        XCTAssertEqual(loan.monthlyAtYear(year: 0), loan.firstMonthly, accuracy: 0.001)
    }

    func testMinimumTermRuleRaisesLargeLoansToFiftyYears() {
        var loan = Loan()
        loan.years = 1
        loan.size = 1_000_000
        XCTAssertEqual(loan.years, 50)
        XCTAssertTrue(loan.includeDownPayment)
        XCTAssertEqual(loan.downPayment, 10)

        // A hand-picked longer term is never shrunk, and an already
        // chosen down payment is left alone.
        var kept = Loan()
        kept.includeDownPayment = true
        kept.downPayment = 25
        kept.years = 30
        kept.size = 5_000_000
        XCTAssertEqual(kept.years, 50)
        XCTAssertEqual(kept.downPayment, 25)

        // Smaller loans get the smaller minimums.
        var small = Loan()
        small.years = 1
        small.size = 600_000
        XCTAssertEqual(small.years, 10)
    }

    func testFlatLoanOwedDecreasesLinearly() {
        let loan = makeLoan()
        let owed = loan.paybackSchedule.map(\.owed)
        for i in 1..<owed.count {
            XCTAssertEqual(owed[i], owed[i - 1] - 40_000, accuracy: 0.001)
        }
    }

    func testAnnuitetHasConstantPaymentAndEndsAtZero() {
        var loan = makeLoan(annuitet: true)
        loan.interest = 2.0
        let schedule = loan.paybackSchedule
        XCTAssertEqual(schedule.count, 25)
        // Annuitet: the yearly payment is constant across all years.
        let dues = schedule.map(\.due)
        for due in dues {
            XCTAssertEqual(due, dues[0], accuracy: 0.001)
        }
        // ...and the debt is gone at the end (rounding tolerance of 1 kr).
        XCTAssertLessThanOrEqual(schedule.last!.owed, 1.0)
        XCTAssertGreaterThanOrEqual(schedule.last!.owed, -1.0)
    }

    func testAnnuitetOwedDecreasesMonotonically() {
        var loan = makeLoan(annuitet: true)
        loan.interest = 2.0
        let owed = loan.paybackSchedule.map(\.owed)
        for i in 1..<owed.count {
            XCTAssertLessThan(owed[i], owed[i - 1])
        }
    }

    func testDownPaymentReducesOwed() {
        var loan = makeLoan()
        loan.includeDownPayment = true
        loan.downPayment = 15
        XCTAssertEqual(loan.owed, 850_000)
    }

    func testRestOwedIsPercentOfAmountForAnnuitet() {
        var loan = makeLoan(annuitet: true)
        loan.includeRest = true
        loan.restPercent = 20
        XCTAssertEqual(loan.restOwed, 200_000)
    }

    func testMonthlyAtYearLaterYearsMatchesSchedule() {
        let loan = makeLoan()
        let schedule = loan.paybackSchedule
        for year in [1, 5, 12] {
            XCTAssertEqual(loan.monthlyAtYear(year: year),
                           schedule.first(where: { $0.year == year })!.due / 12.0,
                           accuracy: 0.001)
        }
    }
}
extension LoanMathTests {
    func testPerYearInterestFallsBackToBaseRate() {
        var loan = makeLoan()
        loan.interest = 2.0
        loan.interestByYear = [2026: 4.0]
        XCTAssertEqual(loan.interest(forYear: 2024), 2.0)
        XCTAssertEqual(loan.interest(forYear: 2026), 4.0)
        XCTAssertEqual(loan.interest(forYear: 2027), 2.0)
    }

    func testPerYearInterestChangesOnlyThatYearForFlatLoan() {
        var loan = makeLoan()
        loan.interest = 0
        let base = loan.paybackSchedule
        loan.interestByYear = [2025: 12.0] // schedule offset 1
        let changed = loan.paybackSchedule
        // Year 0 (2024) untouched: still 0 % interest.
        XCTAssertEqual(changed[0].monthlyInterest, base[0].monthlyInterest, accuracy: 0.001)
        XCTAssertEqual(changed[0].owed, base[0].owed, accuracy: 0.001)
        // Year 1 (2025) at 12 % on the 960 000 remaining: 115 200 interest.
        XCTAssertEqual(changed[1].monthlyInterest * 12, 115_200, accuracy: 0.001)
        // Flat loan: next year's payment uses the 0 % fallback again.
        XCTAssertEqual(changed[2].due, 40_000, accuracy: 0.001)
    }

    func testPerYearInterestKeepsAnnuitetPaymentConstant() {
        var loan = makeLoan(annuitet: true)
        loan.interest = 2.0
        loan.interestByYear = [2026: 6.0]
        let schedule = loan.paybackSchedule
        for bill in schedule {
            XCTAssertEqual(bill.due, schedule[0].due, accuracy: 0.001)
        }
        // Higher rate in 2026 means more interest and less principal that year.
        XCTAssertGreaterThan(schedule[2].monthlyInterest, schedule[1].monthlyInterest)
        XCTAssertLessThan(schedule[2].monthlyMortgage, schedule[1].monthlyMortgage)
    }

    func testOldSavedLoanWithoutInterestByYearDecodes() throws {
        let json = #"{"id":"11111111-1111-1111-1111-111111111111","symbol":"house","color":{"r":1,"g":1,"b":1,"a":1},"title":"Hem","annuitet":false,"size":600000,"interest":2.0,"years":25,"deductible":false,"showSchema":false,"includeDownPayment":false,"downPayment":0,"includeRest":false,"restPercent":0,"startYear":2024}"#
        let loan = try JSONDecoder().decode(Loan.self, from: Data(json.utf8))
        XCTAssertEqual(loan.interestByYear, [:])
        XCTAssertEqual(loan.interest, 2.0)
    }

    func testInterestByYearRoundTrips() throws {
        var loan = makeLoan()
        loan.interestByYear = [2027: 4.25]
        let data = try JSONEncoder().encode(loan)
        let decoded = try JSONDecoder().decode(Loan.self, from: data)
        XCTAssertEqual(decoded.interestByYear, [2027: 4.25])
    }

    func testRemainingDebtUsesCurrentYear() {
        let cost = Cost(bills: [
            Bill(owed: 900_000, due: 100_000, year: 0, monthlyInterest: 3_000, monthlyMortgage: 8_000),
            Bill(owed: 800_000, due: 100_000, year: 1, monthlyInterest: 2_500, monthlyMortgage: 8_000)
        ])
        XCTAssertEqual(cost.remainingDebt(), 900_000)
    }

    /// Regression: remaining debt must follow the calendar, not stay frozen
    /// at the first scheduled year once the loan has run for years.
    func testRemainingDebtFollowsCurrentYearAsLoanAges() {
        let cost = Cost(bills: [
            Bill(owed: 900_000, due: 100_000, year: -2, monthlyInterest: 3_000, monthlyMortgage: 8_000),
            Bill(owed: 800_000, due: 100_000, year: -1, monthlyInterest: 2_500, monthlyMortgage: 8_000),
            Bill(owed: 700_000, due: 100_000, year: 0, monthlyInterest: 2_000, monthlyMortgage: 8_000),
            Bill(owed: 600_000, due: 100_000, year: 1, monthlyInterest: 1_500, monthlyMortgage: 8_000)
        ])
        XCTAssertEqual(cost.remainingDebt(), 700_000)
    }

    func testRemainingDebtForFinishedLoanIsZero() {
        let cost = Cost(bills: [
            Bill(owed: 100_000, due: 100_000, year: -2, monthlyInterest: 500, monthlyMortgage: 8_000),
            Bill(owed: 0, due: 100_000, year: -1, monthlyInterest: 0, monthlyMortgage: 8_000)
        ])
        XCTAssertEqual(cost.remainingDebt(), 0)
    }

    func testRemainingDebtForFutureLoanUsesFirstYear() {
        let cost = Cost(bills: [
            Bill(owed: 900_000, due: 100_000, year: 2, monthlyInterest: 3_000, monthlyMortgage: 8_000),
            Bill(owed: 800_000, due: 100_000, year: 3, monthlyInterest: 2_500, monthlyMortgage: 8_000)
        ])
        XCTAssertEqual(cost.remainingDebt(), 900_000)
    }

    func testRemainingDebtEmptyCost() {
        XCTAssertEqual(Cost(bills: []).remainingDebt(), 0)
    }

    func testRemainingDebtCombinesOldAndFutureLoanSchedules() {
        let old = [
            Bill(owed: 100_000, due: 100_000, year: -2, monthlyInterest: 500, monthlyMortgage: 8_000),
            Bill(owed: 0, due: 100_000, year: -1, monthlyInterest: 0, monthlyMortgage: 8_000)
        ]
        let future = [
            Bill(owed: 900_000, due: 100_000, year: 2, monthlyInterest: 3_000, monthlyMortgage: 8_000),
            Bill(owed: 800_000, due: 100_000, year: 3, monthlyInterest: 2_500, monthlyMortgage: 8_000)
        ]
        let cost = Cost(bills: old + future, schedules: [old, future])
        XCTAssertEqual(cost.remainingDebt(), 900_000)
    }

    func testRemainingDebtFlatBillsSkipsFinishedOldLoan() {
        let cost = Cost(bills: [
            Bill(owed: 0, due: 100_000, year: -1, monthlyInterest: 0, monthlyMortgage: 8_000),
            Bill(owed: 900_000, due: 100_000, year: 2, monthlyInterest: 3_000, monthlyMortgage: 8_000)
        ])
        XCTAssertEqual(cost.remainingDebt(), 900_000)
    }

    func testTotalBillsEmptyCostReturnsNoYears() {
        XCTAssertTrue(Cost(bills: []).totalBills().isEmpty)
    }

    func testStartMonthProratesFirstYear() {
        var loan = makeLoan()  // 1M, 0 %, 25 years
        loan.startMonth = 7    // six months left in the first year
        let schedule = loan.paybackSchedule
        let monthlyPrincipal = 1_000_000.0 / 294.0 // 25 * 12 - 6 payments
        XCTAssertEqual(schedule.count, 25)
        XCTAssertEqual(schedule[0].due, monthlyPrincipal * 6, accuracy: 0.001)
        XCTAssertEqual(schedule[0].owed, 1_000_000 - monthlyPrincipal * 6, accuracy: 0.001)
        XCTAssertEqual(schedule[0].monthlyMortgage, monthlyPrincipal, accuracy: 0.001)
        XCTAssertEqual(schedule[1].due, monthlyPrincipal * 12, accuracy: 0.001)
        XCTAssertEqual(schedule.last!.owed, 0, accuracy: 0.001)
    }

    func testMidYearAnnuitetReachesRest() {
        var loan = makeLoan(annuitet: true)
        loan.interest = 2.0
        loan.startMonth = 7
        loan.includeRest = true
        loan.restPercent = 20
        let schedule = loan.paybackSchedule
        XCTAssertEqual(schedule.last!.owed, Double(loan.restOwed), accuracy: 0.001)
        XCTAssertEqual(schedule[0].due, schedule[1].due * 0.5, accuracy: 0.001)
    }

    func testRateOverridesStillReachRest() {
        var loan = makeLoan(annuitet: true)
        loan.interest = 2.0
        loan.interestByYear = [2026: 6.0]
        loan.includeRest = true
        loan.restPercent = 20
        XCTAssertEqual(loan.paybackSchedule.last!.owed, Double(loan.restOwed), accuracy: 0.001)
    }

    func testStartMonthJanuaryMatchesFullYearSchedule() {
        let loan = makeLoan()
        XCTAssertEqual(loan.paybackSchedule[0].due, 40_000, accuracy: 0.001)
        XCTAssertEqual(loan.paybackSchedule[0].owed, 960_000, accuracy: 0.001)
    }

    func testBillRecordsAppliedInterestRate() {
        var loan = makeLoan()
        loan.interest = 3.0
        loan.interestByYear = [2025: 2.5]
        let schedule = loan.paybackSchedule
        XCTAssertEqual(schedule[0].interestRate ?? -1, 3.0, accuracy: 0.001)
        XCTAssertEqual(schedule[1].interestRate ?? -1, 2.5, accuracy: 0.001)  // override wins
        XCTAssertEqual(schedule[2].interestRate ?? -1, 3.0, accuracy: 0.001)
    }

    func testTotalBillsCarriesRateOnlyWhenUniform() {
        let uniform = Cost(bills: [
            Bill(owed: 900_000, due: 100_000, year: 0, monthlyInterest: 3_000, monthlyMortgage: 8_000, interestRate: 2.0),
            Bill(owed: 800_000, due: 100_000, year: 1, monthlyInterest: 2_500, monthlyMortgage: 8_000, interestRate: 2.0)
        ])
        XCTAssertEqual(uniform.totalBills().first?.interestRate, 2.0)
        let mixed = Cost(bills: [
            Bill(owed: 900_000, due: 100_000, year: 0, monthlyInterest: 3_000, monthlyMortgage: 8_000, interestRate: 2.0),
            Bill(owed: 800_000, due: 100_000, year: 0, monthlyInterest: 2_500, monthlyMortgage: 8_000, interestRate: 4.5)
        ])
        XCTAssertNil(mixed.totalBills().first?.interestRate)
    }

    func testBillDecodesWithoutInterestRate() throws {
        let json = #"{"id":"11111111-1111-1111-1111-111111111111","owed":900000,"due":100000,"year":0,"monthlyInterest":3000,"monthlyMortgage":8000}"#
        let bill = try JSONDecoder().decode(Bill.self, from: Data(json.utf8))
        XCTAssertNil(bill.interestRate)
    }

    func testStartMonthDefaultsToJanuaryInOldSave() throws {
        let json = #"{"id":"11111111-1111-1111-1111-111111111111","symbol":"house","color":{"r":1,"g":1,"b":1,"a":1},"title":"Hem","annuitet":false,"size":600000,"interest":2.0,"years":25,"deductible":false,"showSchema":false,"includeDownPayment":false,"downPayment":0,"includeRest":false,"restPercent":0,"startYear":2024}"#
        let loan = try JSONDecoder().decode(Loan.self, from: Data(json.utf8))
        XCTAssertEqual(loan.startMonth, 1)
    }

    /// Regression: the published payment must use the CURRENT year's split,
    /// not the start year's — a low bound rate in the start year made the
    /// Budget's Ränta/Amortering rows disagree with the Lån tab.
    func testLoanPaymentUsesCurrentYearSplitNotStartYear() {
        var loan = makeLoan()
        loan.startYear = 2022           // offset -2 with loanReferenceYear 2024
        loan.interest = 3.58
        loan.interestByYear = [2022: 1.2]   // low bound rate when it started
        let payment = Loan.loanPayment(for: loan)
        XCTAssertNotNil(payment)
        let currentBill = loan.paybackSchedule.first(where: { $0.year == 0 })!
        XCTAssertEqual(payment!.monthlyInterest, currentBill.monthlyInterest, accuracy: 0.001)
        XCTAssertEqual(payment!.monthlyMortgage, currentBill.monthlyMortgage, accuracy: 0.001)
        XCTAssertEqual(payment!.monthly, currentBill.monthlyInterest + currentBill.monthlyMortgage, accuracy: 0.001)
        // And clearly not the start year's low-rate split.
        let startBill = loan.paybackSchedule.first(where: { $0.year == loan.start })!
        XCTAssertGreaterThan(payment!.monthlyInterest, startBill.monthlyInterest)
    }

    /// Regression: a loan whose term ended before this year must publish
    /// nothing — its last year's payment must not keep showing as a cost.
    func testLoanPaymentIsNilForFinishedLoan() {
        var loan = makeLoan()
        loan.startYear = 2020           // offset -4 with loanReferenceYear 2024
        loan.years = 3                  // last offset -2: fully repaid
        XCTAssertNil(Loan.loanPayment(for: loan))
    }

    func testLoanPaymentFallsBackToFirstYearForFutureLoan() {
        var loan = makeLoan()
        loan.startYear = 2026           // offset +2: not started yet
        loan.interest = 2.0
        let payment = Loan.loanPayment(for: loan)
        XCTAssertNotNil(payment)
        XCTAssertEqual(payment!.monthlyInterest, loan.paybackSchedule[0].monthlyInterest, accuracy: 0.001)
    }

    func testSimulationScheduleIncludesPrestartDebtForFutureLoan() {
        var loan = makeLoan()
        loan.years = 2
        loan.startYear = 2026           // offset +2
        let bills = Loan.simulationSchedule(for: [loan], throughOffset: 3)
        XCTAssertEqual(bills.map(\.year), [0, 1, 2, 3])
        XCTAssertEqual(bills[0].owed, Double(loan.owed), accuracy: 0.001)
        XCTAssertEqual(bills[1].owed, Double(loan.owed), accuracy: 0.001)
        XCTAssertEqual(bills[2].owed, 500_000, accuracy: 0.001)
        XCTAssertEqual(bills[3].owed, 0, accuracy: 0.001)
        XCTAssertEqual(bills[0].monthlyMortgage, 0, accuracy: 0.001)
        XCTAssertEqual(bills[2].monthlyMortgage, 500_000 / 12, accuracy: 0.001)
    }

    func testSimulationScheduleMarksFinishedLoanPaidOff() {
        var loan = makeLoan()
        loan.startYear = 2020           // offset -4
        loan.years = 3                  // last offset -2
        let bills = Loan.simulationSchedule(for: [loan], throughOffset: 2)
        XCTAssertEqual(bills.count, 3)
        for bill in bills {
            XCTAssertEqual(bill.owed, 0, accuracy: 0.001)
            XCTAssertEqual(bill.monthlyMortgage, 0, accuracy: 0.001)
        }
    }

    func testSimulationScheduleCarriesBalloonDebtAfterSchedule() {
        var loan = makeLoan()
        loan.startYear = 2020           // offset -4
        loan.years = 3                  // last offset -2
        loan.includeRest = true
        loan.restPercent = 20
        let bills = Loan.simulationSchedule(for: [loan], throughOffset: 2)
        XCTAssertEqual(bills.map(\.owed), [200_000.0, 200_000.0, 200_000.0])
        for bill in bills {
            XCTAssertEqual(bill.monthlyMortgage, 0, accuracy: 0.001)
        }
    }

    func testSimulationScheduleUsesProratedPaymentForPartialFirstYear() {
        var loan = makeLoan()
        loan.years = 2
        loan.startMonth = 7 // six payments in the first calendar year
        let schedule = loan.paybackSchedule
        let bills = Loan.simulationSchedule(for: [loan], throughOffset: 1)

        XCTAssertEqual(bills[0].due, schedule[0].due, accuracy: 0.001)
        XCTAssertEqual(bills[0].monthlyMortgage, schedule[0].due / 12.0, accuracy: 0.001)
        XCTAssertEqual(bills[1].monthlyMortgage, schedule[1].due / 12.0, accuracy: 0.001)
        // The current-payment API deliberately keeps the full active-month
        // payment, rather than the simulation's yearly average.
        XCTAssertEqual(
            Loan.loanPayment(for: loan)!.monthly,
            schedule[0].monthlyInterest + schedule[0].monthlyMortgage,
            accuracy: 0.001
        )
    }

    func testSimulationScheduleAggregatesCurrentAndFutureLoans() {
        var current = makeLoan()
        current.years = 2
        var future = makeLoan()
        future.years = 2
        future.startYear = 2026         // offset +2
        let bills = Loan.simulationSchedule(for: [current, future], throughOffset: 3)
        XCTAssertEqual(bills[0].owed, 1_500_000, accuracy: 0.001)
        XCTAssertEqual(bills[1].owed, 1_000_000, accuracy: 0.001)
        XCTAssertEqual(bills[2].owed, 500_000, accuracy: 0.001)
        XCTAssertEqual(bills[3].owed, 0, accuracy: 0.001)
    }
}
