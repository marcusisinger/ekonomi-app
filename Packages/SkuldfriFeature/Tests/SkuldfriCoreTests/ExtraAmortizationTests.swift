import XCTest
import EconomyKit
@testable import SkuldfriCore

final class ExtraAmortizationTests: XCTestCase {
    private var previousReferenceYear = 0

    override func setUp() {
        super.setUp()
        previousReferenceYear = loanReferenceYear
        loanReferenceYear = 2024
    }

    override func tearDown() {
        loanReferenceYear = previousReferenceYear
        super.tearDown()
    }

    private func makeLoan(annuity: Bool = false, interest: Double = 0) -> Loan {
        var loan = Loan(
            annuitet: annuity,
            size: 120_000,
            interest: interest,
            years: 2,
            extraAmortization: 1_000,
            extraAmortizationStartYear: 2024,
            startYear: 2024
        )
        loan.includeDownPayment = false
        loan.downPayment = 0
        return loan
    }

    func testFlatExtraPaymentShortensScheduleAndPublishesMonthlyPayment() throws {
        var loan = makeLoan()
        loan.years = 4
        let schedule = loan.paybackSchedule

        XCTAssertEqual(schedule.count, 3)
        XCTAssertLessThan(schedule.count, loan.years)
        XCTAssertEqual(try XCTUnwrap(schedule.last).owed, 0, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(schedule.first).monthlyMortgage, 3_500, accuracy: 0.001)
        XCTAssertEqual(loan.monthlyAtYear(year: 0), 3_500, accuracy: 0.001)
        XCTAssertEqual(loan.monthlyAtYear(year: 1), 3_500, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(Loan.loanPayment(for: loan)).monthly, 3_500, accuracy: 0.001)
    }

    func testExtraPaymentDoesNotRewriteEarlierBills() throws {
        var loan = makeLoan(interest: 12)
        loan.startYear = 2022
        loan.years = 4
        loan.extraAmortizationStartYear = 2024
        var baseline = Loan(
            annuitet: loan.annuitet,
            size: loan.size,
            interest: loan.interest,
            years: loan.years,
            deductible: loan.deductible,
            startYear: loan.startYear,
            startMonth: loan.startMonth,
            interestByYear: loan.interestByYear
        )
        baseline.includeDownPayment = false
        baseline.downPayment = 0

        for year in -2...(-1) {
            let original = try XCTUnwrap(baseline.paybackSchedule.first(where: { $0.year == year }))
            let changed = try XCTUnwrap(loan.paybackSchedule.first(where: { $0.year == year }))
            XCTAssertEqual(changed.owed, original.owed, accuracy: 0.001)
            XCTAssertEqual(changed.due, original.due, accuracy: 0.001)
        }
    }

    func testInterestDeclinesWithRemainingPrincipal() throws {
        var loan = makeLoan(interest: 12)
        loan.years = 4
        loan.extraAmortization = 0
        loan.extraAmortizationStartYear = nil
        let baseline = loan.paybackSchedule

        loan.extraAmortization = 1_000
        loan.extraAmortizationStartYear = 2024
        let schedule = loan.paybackSchedule
        let first = try XCTUnwrap(schedule.first)
        let original = try XCTUnwrap(baseline.first)

        // The first extra payment reduces principal immediately, so the second
        // month's interest must be lower than the first month's interest.
        XCTAssertLessThan(first.monthlyInterest, original.monthlyInterest)
        XCTAssertEqual(first.monthlyMortgage, 3_500, accuracy: 0.001)
        XCTAssertEqual(schedule.last?.owed ?? -1, 0, accuracy: 0.001)
    }

    func testAnnuityExtraPaymentAlsoEndsEarly() throws {
        var loan = makeLoan(annuity: true, interest: 12)
        loan.years = 3
        loan.extraAmortization = 10_000
        let schedule = loan.paybackSchedule

        XCTAssertLessThan(schedule.count, loan.years)
        XCTAssertEqual(try XCTUnwrap(schedule.last).owed, 0, accuracy: 0.001)
        XCTAssertGreaterThan(loan.totalInterestCost, 0)
    }

    func testClearExtraAmortizationResetsValueAndStartYear() {
        var loan = makeLoan()

        loan.clearExtraAmortization()

        XCTAssertEqual(loan.extraAmortization, 0)
        XCTAssertNil(loan.extraAmortizationStartYear)
    }

    func testPayoffMonthsAndMonthsSavedByExtraAmortization() {
        var loan = makeLoan()

        XCTAssertEqual(loan.paybackMonths, 20)
        XCTAssertEqual(loan.monthsSavedByExtraAmortization, 4)

        loan.extraAmortization = 0
        loan.extraAmortizationStartYear = nil
        XCTAssertEqual(loan.paybackMonths, 24)
        XCTAssertEqual(loan.monthsSavedByExtraAmortization, 0)
    }

    func testExtraAmortizationRoundTripsThroughCodable() throws {
        let loan = makeLoan()
        let decoded = try JSONDecoder().decode(Loan.self, from: JSONEncoder().encode(loan))

        XCTAssertEqual(decoded.extraAmortization, 1_000)
        XCTAssertEqual(decoded.extraAmortizationStartYear, 2024)
        XCTAssertEqual(decoded.paybackSchedule.count, loan.paybackSchedule.count)
    }

    func testOldSaveDefaultsExtraAmortizationToZero() throws {
        let json = #"{"id":"11111111-1111-1111-1111-111111111111","symbol":"house","color":{"r":1,"g":1,"b":1,"a":1},"title":"Hem","annuitet":false,"size":600000,"interest":2.0,"years":25,"deductible":false,"showSchema":false,"includeDownPayment":false,"downPayment":0,"includeRest":false,"restPercent":0,"startYear":2024}"#
        let loan = try JSONDecoder().decode(Loan.self, from: Data(json.utf8))

        XCTAssertEqual(loan.extraAmortization, 0)
        XCTAssertNil(loan.extraAmortizationStartYear)
        XCTAssertEqual(loan.paybackSchedule.count, 25)
    }
}
