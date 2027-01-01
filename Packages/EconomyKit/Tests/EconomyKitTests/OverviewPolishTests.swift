import XCTest
@testable import EconomyKit

final class OverviewPolishTests: XCTestCase {
    func testHomeRoundingUsesNearestFiftyWithoutChangingSign() {
        XCTAssertEqual(EconomyLocale.roundedToNearest50(65_777), 65_800)
        XCTAssertEqual(EconomyLocale.roundedToNearest50(-43_509), -43_500)
        XCTAssertEqual(EconomyLocale.roundedToNearest50(18_268), 18_250)
        XCTAssertEqual(EconomyLocale.roundedToNearest50(22_268), 22_250)
        XCTAssertEqual(EconomyLocale.roundedToNearest50(499), 500)
        XCTAssertEqual(EconomyLocale.roundedToNearest50(500), 500)
        XCTAssertEqual(EconomyLocale.roundedToNearest50(24), 0)
        XCTAssertEqual(EconomyLocale.roundedToNearest50(25), 50)
        XCTAssertEqual(EconomyLocale.roundedToNearest50(-25), -50)
    }

    func testBudgetSummariesUseTheSameFiftyKrPreference() {
        XCTAssertEqual(EconomyLocale.budgetAmount(64_527, rounded: true), 64_550)
        XCTAssertEqual(EconomyLocale.budgetAmount(-28_506, rounded: true), -28_500)
        XCTAssertEqual(EconomyLocale.budgetAmount(-3_110, rounded: true), -3_100)
        XCTAssertEqual(EconomyLocale.budgetAmount(64_527, rounded: false), 64_527)
    }

    func testBudgetItemFormatterRoundsOnlyPresentation() {
        let formatter = EconomyLocale.roundedBudgetItemFormatter
        XCTAssertEqual(formatter.string(from: NSNumber(value: 64_527)), "64 550")
        XCTAssertEqual(formatter.string(from: NSNumber(value: -28_506)), EconomyLocale.kr(-28_500))
        XCTAssertEqual(formatter.number(from: "64527")?.intValue, 64_527)
        XCTAssertEqual(EconomyLocale.budgetKr(64_527, rounded: true), "64 550")
    }

    func testApproximateAmountIsMarked() {
        XCTAssertTrue(EconomyLocale.approximateKr(65_777).hasPrefix("≈ "))
        XCTAssertTrue(EconomyLocale.approximateKr(65_777).contains("65 800"))
    }

    func testOverviewAmountCanUseExactOrRoundedFullAmounts() {
        XCTAssertEqual(
            EconomyLocale.overviewAmount(65_777, rounded: false, abbreviated: false, swedish: true),
            "65 777 kr")
        XCTAssertEqual(
            EconomyLocale.overviewAmount(65_777, rounded: true, abbreviated: false, swedish: false),
            "≈ 65 800 kr")
        XCTAssertEqual(
            EconomyLocale.overviewAmount(-43_509, rounded: true, abbreviated: false, swedish: true),
            "≈ −43 500 kr")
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
        XCTAssertEqual(
            EconomyLocale.overviewAmount(1_250, rounded: true, abbreviated: true, swedish: true),
            "≈ 1,25 tkr")
        XCTAssertEqual(
            EconomyLocale.overviewAmount(1_250, rounded: true, abbreviated: true, swedish: false),
            "≈ 1.25k kr")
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
