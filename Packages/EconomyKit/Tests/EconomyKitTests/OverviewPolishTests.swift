import XCTest
@testable import EconomyKit

final class OverviewPolishTests: XCTestCase {
    func testHomeRoundingUsesNearestThousandWithoutChangingSign() {
        XCTAssertEqual(EconomyLocale.roundedToThousand(65_777), 66_000)
        XCTAssertEqual(EconomyLocale.roundedToThousand(-43_509), -44_000)
        XCTAssertEqual(EconomyLocale.roundedToThousand(18_268), 18_000)
        XCTAssertEqual(EconomyLocale.roundedToThousand(22_268), 22_000)
        XCTAssertEqual(EconomyLocale.roundedToThousand(499), 0)
        XCTAssertEqual(EconomyLocale.roundedToThousand(500), 1_000)
    }

    func testApproximateAmountIsMarked() {
        XCTAssertTrue(EconomyLocale.approximateKr(65_777).hasPrefix("≈ "))
        XCTAssertTrue(EconomyLocale.approximateKr(65_777).contains("66"))
    }

    func testPreparedSuggestionCanBeClearedWithoutDismissingTip() {
        let store = EconomyStore()
        let suggestion = SurplusSuggestion(
            amount: 18_268,
            loanPaymentMonthly: 14_500,
            extraMonthly: 4_567
        )

        store.prepareAmortizationSuggestion(suggestion)
        XCTAssertEqual(store.values.pendingAmortizationSuggestion, suggestion)
        store.clearAmortizationSuggestion()
        XCTAssertNil(store.values.pendingAmortizationSuggestion)
        XCTAssertEqual(store.values.amortizationTipDismissedAt, 0)
    }

    func testFallbackSuggestionKeepsExactExtraAmount() {
        let suggestion = SurplusSuggestion(
            amount: 10_000,
            loanPaymentMonthly: 5_000,
            extraMonthly: 2_500
        )
        XCTAssertEqual(suggestion.extraMonthly, 2_500)
        XCTAssertNil(suggestion.impact)
    }
}
