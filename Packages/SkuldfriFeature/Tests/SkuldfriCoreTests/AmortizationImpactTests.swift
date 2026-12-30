import XCTest
import EconomyKit
@testable import SkuldfriCore

final class AmortizationImpactTests: XCTestCase {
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

    private func makeLoan(
        annuity: Bool = false,
        interest: Double = 0,
        years: Int = 2
    ) -> Loan {
        var loan = Loan(
            annuitet: annuity,
            size: 120_000,
            interest: interest,
            years: years,
            startYear: 2024
        )
        loan.includeDownPayment = false
        loan.downPayment = 0
        return loan
    }

    func testFlatZeroInterestShortensPayoff() throws {
        let profile = try XCTUnwrap(makeLoan().amortizationProfile)
        let impact = try XCTUnwrap(extraAmortizationImpact(for: [profile], extraMonthly: 1_000))

        XCTAssertEqual(impact.extraMonthly, 1_000)
        XCTAssertEqual(impact.interestSaved, 0)
        XCTAssertEqual(impact.monthsSaved, 4) // 24 months -> 20 months
    }

    func testFlatInterestSavingUsesYearlyScheduleConvention() throws {
        let profile = try XCTUnwrap(makeLoan(interest: 12).amortizationProfile)
        let impact = try XCTUnwrap(extraAmortizationImpact(for: [profile], extraMonthly: 1_000))

        // Baseline interest: 14 400 + 7 200 = 21 600.
        // Extra payment: 14 400 + 3 840 = 18 240; payoff is four months sooner.
        XCTAssertEqual(impact.interestSaved, 3_360)
        XCTAssertEqual(impact.monthsSaved, 4)
    }

    func testAnnuityExtraPaymentSavesInterestAndTime() throws {
        let profile = try XCTUnwrap(makeLoan(annuity: true, interest: 12).amortizationProfile)
        let impact = try XCTUnwrap(extraAmortizationImpact(for: [profile], extraMonthly: 1_000))

        XCTAssertGreaterThan(impact.interestSaved, 0)
        XCTAssertGreaterThan(impact.monthsSaved, 0)
    }

    func testSuggestionUsesQuarterOfDisposableSurplus() throws {
        let profile = try XCTUnwrap(makeLoan().amortizationProfile)
        let suggestion = try XCTUnwrap(extraAmortizationSuggestion(
            balance: 10_000,
            loanPaymentMonthly: 5_000,
            loanProfiles: [profile]
        ))

        XCTAssertEqual(suggestion.amount, 10_000)
        XCTAssertEqual(suggestion.impact?.extraMonthly, 2_500)
        XCTAssertEqual(suggestion.impact?.monthsSaved, 8) // 24 months -> 16 months
    }

    func testSuggestionFallsBackWhenProfilesAreUnavailable() {
        let suggestion = extraAmortizationSuggestion(
            balance: 10_000,
            loanPaymentMonthly: 5_000,
            loanProfiles: []
        )

        XCTAssertNotNil(suggestion)
        XCTAssertNil(suggestion?.impact)
    }

    func testProfileUsesPreviousYearDebtForOldLoan() throws {
        var loan = makeLoan(interest: 12, years: 3)
        loan.startYear = 2022
        let schedule = loan.paybackSchedule
        let previous = try XCTUnwrap(schedule.first(where: { $0.year == -1 }))
        let current = try XCTUnwrap(schedule.first(where: { $0.year == 0 }))
        let profile = try XCTUnwrap(loan.amortizationProfile)

        XCTAssertEqual(profile.remainingDebt, previous.owed, accuracy: 0.001)
        XCTAssertEqual(profile.monthlyPayment, current.monthlyInterest + current.monthlyMortgage, accuracy: 0.001)
        XCTAssertEqual(profile.annualInterestRates[0], 0.12, accuracy: 0.0001)
        XCTAssertEqual(profile.monthsInYear[0], 12)
    }

    func testProfileProratesMidYearStart() throws {
        var loan = makeLoan()
        loan.startMonth = 7
        let profile = try XCTUnwrap(loan.amortizationProfile)

        XCTAssertEqual(profile.monthsInYear[0], 6)
        XCTAssertEqual(profile.monthsInYear.count, 2)
    }

    func testMultipleLoansShareTheExtraPayment() throws {
        let first = try XCTUnwrap(makeLoan().amortizationProfile)
        let second = try XCTUnwrap(makeLoan().amortizationProfile)
        let impact = try XCTUnwrap(extraAmortizationImpact(
            for: [first, second],
            extraMonthly: 1_000
        ))

        XCTAssertEqual(impact.extraMonthly, 1_000)
        XCTAssertEqual(impact.monthsSaved, 2) // each loan: 24 -> 22 months
    }
}
