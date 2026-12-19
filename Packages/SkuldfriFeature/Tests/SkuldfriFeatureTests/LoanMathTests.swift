import XCTest
@testable import SkuldfriFeature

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
        return loan
    }

    func testFlatLoanZeroInterest() {
        let loan = makeLoan()
        XCTAssertEqual(loan.mortgage, 40_000)          // 1 000 000 / 25
        XCTAssertEqual(loan.firstMonthly, 40_000 / 12, accuracy: 0.001)
        let schedule = loan.paybackSchedule
        XCTAssertEqual(schedule.count, 25)
        XCTAssertEqual(loan.owedAtYear(0), 1_000_000)
        XCTAssertEqual(loan.owedAtYear(24), 0)         // fully paid in the last year
        XCTAssertEqual(loan.monthlyAtYear(year: 0), loan.firstMonthly, accuracy: 0.001)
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
    func testRemainingDebtUsesFirstScheduledYear() {
        let cost = Cost(bills: [
            Bill(owed: 900_000, due: 100_000, year: 0, monthlyInterest: 3_000, monthlyMortgage: 8_000),
            Bill(owed: 800_000, due: 100_000, year: 1, monthlyInterest: 2_500, monthlyMortgage: 8_000)
        ])
        XCTAssertEqual(cost.remainingDebt(), 900_000)
    }

    func testRemainingDebtEmptyCost() {
        XCTAssertEqual(Cost(bills: []).remainingDebt(), 0)
    }
}
