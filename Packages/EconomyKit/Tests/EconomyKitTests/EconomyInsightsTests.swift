import XCTest
@testable import EconomyKit

final class EconomyInsightsTests: XCTestCase {
    // MARK: - linkedAmount (store linkage rules)

    func testLinkedAmountSalary() {
        let values = EconomyValues(netSalaryMonthly: 32_000)
        XCTAssertEqual(linkedAmount(for: .salary, in: values), 32_000)
    }

    func testLinkedAmountLoanRoundsToKr() {
        let values = EconomyValues(loanPaymentMonthly: 14_549.6)
        XCTAssertEqual(linkedAmount(for: .loan, in: values), 14_550)
    }

    func testLinkedAmountParentalLeave() {
        let values = EconomyValues(parentalLeaveMonthly: 22_000)
        XCTAssertEqual(linkedAmount(for: .parentalLeave, in: values), 22_000)
    }

    func testLinkedAmountNilWhen unpublished() {
        let values = EconomyValues()
        XCTAssertNil(linkedAmount(for: .salary, in: values))
        XCTAssertNil(linkedAmount(for: .loan, in: values))
        XCTAssertNil(linkedAmount(for: .parentalLeave, in: values))
    }

    // MARK: - percentOfNetSalary

    func testPercentOfNetSalary() {
        XCTAssertEqual(percentOfNetSalary(paymentMonthly: 14_500, netSalaryMonthly: 32_000), 45)
        XCTAssertEqual(percentOfNetSalary(paymentMonthly: 8_000, netSalaryMonthly: 32_000), 25)
    }

    func testPercentRounds() {
        // 100/900 = 11.11… % -> 11
        XCTAssertEqual(percentOfNetSalary(paymentMonthly: 100, netSalaryMonthly: 900), 11)
    }

    func testPercentNilForZeroOrMissingSalary() {
        XCTAssertNil(percentOfNetSalary(paymentMonthly: 14_500, netSalaryMonthly: nil))
        XCTAssertNil(percentOfNetSalary(paymentMonthly: 14_500, netSalaryMonthly: 0))
    }

    func testPercentAboveHundredIsShownUnclamped() {
        XCTAssertEqual(percentOfNetSalary(paymentMonthly: 25_000, netSalaryMonthly: 20_000), 125)
    }

    // MARK: - surplusSuggestion

    func testSurplusSuggestionWhenPositiveBalanceAndLoan() {
        let suggestion = surplusSuggestion(balance: 17_500, loanPaymentMonthly: 14_500)
        XCTAssertEqual(suggestion?.amount, 17_500)
        XCTAssertEqual(suggestion?.loanPaymentMonthly, 14_500)
    }

    func testNoSuggestionWithoutLoan() {
        XCTAssertNil(surplusSuggestion(balance: 17_500, loanPaymentMonthly: nil))
        XCTAssertNil(surplusSuggestion(balance: 17_500, loanPaymentMonthly: 0))
    }

    func testNoSuggestionWithoutSurplus() {
        XCTAssertNil(surplusSuggestion(balance: 0, loanPaymentMonthly: 14_500))
        XCTAssertNil(surplusSuggestion(balance: -500, loanPaymentMonthly: 14_500))
        XCTAssertNil(surplusSuggestion(balance: nil, loanPaymentMonthly: 14_500))
    }
}