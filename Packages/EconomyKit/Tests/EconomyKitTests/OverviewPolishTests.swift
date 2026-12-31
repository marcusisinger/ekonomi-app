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

    func testOverviewAmountCanUseExactOrRoundedFullAmounts() {
        XCTAssertEqual(
            EconomyLocale.overviewAmount(65_777, rounded: false, abbreviated: false, swedish: true),
            "65 777 kr")
        XCTAssertEqual(
            EconomyLocale.overviewAmount(65_777, rounded: true, abbreviated: false, swedish: false),
            "≈ 66 000 kr")
        XCTAssertEqual(
            EconomyLocale.overviewAmount(-43_509, rounded: true, abbreviated: false, swedish: true),
            "≈ −44 000 kr")
    }

    func testOverviewAmountAbbreviatesThousandsInBothLanguages() {
        XCTAssertEqual(
            EconomyLocale.overviewAmount(1_000, rounded: true, abbreviated: true, swedish: true),
            "≈ 1 tkr")
        XCTAssertEqual(
            EconomyLocale.overviewAmount(1_000, rounded: true, abbreviated: true, swedish: false),
            "≈ 1k kr")
        XCTAssertEqual(
            EconomyLocale.overviewAmount(1_500, rounded: false, abbreviated: true, swedish: true),
            "1,5 tkr")
        XCTAssertEqual(
            EconomyLocale.overviewAmount(1_500, rounded: false, abbreviated: true, swedish: false),
            "1.5k kr")
    }

    func testOverviewAmountKeepsMonthlySuffixInCompactForm() {
        XCTAssertEqual(
            EconomyLocale.overviewAmount(12_000, rounded: true, abbreviated: true, swedish: true,
                                         suffix: "kr/mån"),
            "≈ 12 tkr/mån")
        XCTAssertEqual(
            EconomyLocale.overviewAmount(12_000, rounded: true, abbreviated: true, swedish: false,
                                         suffix: "kr/mo"),
            "≈ 12k kr/mo")
    }

    func testDisplayPreferencesPersistAndReset() {
        let suiteName = UUID().uuidString
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = EconomyStore(defaults: defaults)
        XCTAssertTrue(store.values.roundHomeAmounts)
        XCTAssertFalse(store.values.abbreviateHomeAmounts)

        store.setRoundHomeAmounts(false)
        store.setAbbreviateHomeAmounts(true)
        let restored = EconomyStore(defaults: defaults)
        XCTAssertFalse(restored.values.roundHomeAmounts)
        XCTAssertTrue(restored.values.abbreviateHomeAmounts)

        restored.resetTipPreferences()
        XCTAssertTrue(restored.values.roundHomeAmounts)
        XCTAssertFalse(restored.values.abbreviateHomeAmounts)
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
