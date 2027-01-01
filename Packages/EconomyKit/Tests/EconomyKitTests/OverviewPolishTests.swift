import XCTest
@testable import EconomyKit

final class OverviewPolishTests: XCTestCase {
    func testNearestFiftyHelperWithoutChangingSign() {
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

    func testDisplayRoundingUsesMagnitudeBasedIncrements() {
        XCTAssertEqual(EconomyLocale.roundedForDisplay(21), 20)
        XCTAssertEqual(EconomyLocale.roundedForDisplay(-21), -20)
        XCTAssertEqual(EconomyLocale.roundedForDisplay(25), 30)
        XCTAssertEqual(EconomyLocale.roundedForDisplay(-25), -30)
        XCTAssertEqual(EconomyLocale.roundedForDisplay(49), 50)
        XCTAssertEqual(EconomyLocale.roundedForDisplay(50), 50)
        XCTAssertEqual(EconomyLocale.roundedForDisplay(75), 80)
        XCTAssertEqual(EconomyLocale.roundedForDisplay(-75), -80)
        XCTAssertEqual(EconomyLocale.roundedForDisplay(999), 1_000)
        XCTAssertEqual(EconomyLocale.roundedForDisplay(1_000), 1_000)
        XCTAssertEqual(EconomyLocale.roundedForDisplay(1_250), 1_300)
        XCTAssertEqual(EconomyLocale.roundedForDisplay(-1_250), -1_300)
        XCTAssertEqual(EconomyLocale.roundedForDisplay(1_350), 1_400)
        XCTAssertEqual(EconomyLocale.roundedForDisplay(9_999), 10_000)
        XCTAssertEqual(EconomyLocale.roundedForDisplay(10_000), 10_000)
        XCTAssertEqual(EconomyLocale.roundedForDisplay(12_500), 13_000)
        XCTAssertEqual(EconomyLocale.roundedForDisplay(-12_500), -13_000)
        XCTAssertEqual(EconomyLocale.roundedForDisplay(38_600), 39_000)
        XCTAssertEqual(EconomyLocale.roundedForDisplay(65_777), 66_000)
    }

    func testBudgetSummariesUseMagnitudeBasedRounding() {
        XCTAssertEqual(EconomyLocale.budgetAmount(64_527, rounded: true), 65_000)
        XCTAssertEqual(EconomyLocale.budgetAmount(-28_506, rounded: true), -29_000)
        XCTAssertEqual(EconomyLocale.budgetAmount(-3_110, rounded: true), -3_100)
        XCTAssertEqual(EconomyLocale.budgetAmount(64_527, rounded: false), 64_527)
        XCTAssertEqual(EconomyLocale.budgetAmount(21, rounded: true), 20)
        XCTAssertEqual(EconomyLocale.budgetAmount(-21, rounded: true), -20)
        XCTAssertEqual(EconomyLocale.budgetAmount(49, rounded: true), 50)
        XCTAssertEqual(EconomyLocale.budgetAmount(1_250, rounded: true), 1_300)
        XCTAssertEqual(EconomyLocale.budgetAmount(1_250, rounded: false), 1_250)
        XCTAssertEqual(EconomyLocale.budgetAmount(12_500, rounded: true), 13_000)
        XCTAssertEqual(EconomyLocale.budgetAmount(38_600, rounded: true), 39_000)
    }

    func testBudgetItemFormatterRoundsOnlyPresentation() {
        let small = EconomyLocale.roundedBudgetItemFormatter10
        XCTAssertEqual(small.string(from: NSNumber(value: 21)), "20")
        XCTAssertEqual(small.number(from: "21")?.intValue, 21)

        let hundred = EconomyLocale.roundedBudgetItemFormatter100
        XCTAssertEqual(hundred.string(from: NSNumber(value: 1_250)), "1 300")
        XCTAssertEqual(hundred.string(for: NSNumber(value: 1_250)), "1 300")
        XCTAssertEqual(hundred.number(from: "1250")?.intValue, 1_250)

        let huge = EconomyLocale.roundedBudgetItemFormatter1000
        XCTAssertEqual(huge.string(from: NSNumber(value: 12_500)), "13 000")
        XCTAssertEqual(huge.number(from: "12500")?.intValue, 12_500)

        XCTAssertEqual(EconomyLocale.budgetKr(64_527, rounded: true), "65 000")
        XCTAssertTrue(EconomyLocale.budgetItemFormatter(for: 21, rounded: true) === small)
        XCTAssertTrue(EconomyLocale.budgetItemFormatter(for: 499, rounded: true) === small)
        XCTAssertTrue(EconomyLocale.budgetItemFormatter(for: 1_250, rounded: true) === hundred)
        XCTAssertTrue(EconomyLocale.budgetItemFormatter(for: 64_527, rounded: true) === huge)
        XCTAssertTrue(EconomyLocale.budgetItemFormatter(for: 21, rounded: false) === EconomyLocale.krFormatter)
    }

    func testBudgetItemFormatterCopyPreservesRoundingIncrement() {
        let formatter = EconomyLocale.roundedBudgetItemFormatter100
        let copied = formatter.copy() as! NumberFormatter

        XCTAssertEqual(copied.roundingIncrement?.intValue, 100)
        XCTAssertEqual(copied.string(from: NSNumber(value: 1_250)), "1 300")
        XCTAssertEqual(copied.string(for: NSNumber(value: 1_250)), "1 300")
        XCTAssertEqual(copied.number(from: "1250")?.intValue, 1_250)
    }

    func testApproximateAmountIsMarked() {
        XCTAssertTrue(EconomyLocale.approximateKr(65_777).hasPrefix("≈ "))
        XCTAssertTrue(EconomyLocale.approximateKr(65_777).contains("66 000"))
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
        XCTAssertEqual(
            EconomyLocale.overviewAmount(21, rounded: true, abbreviated: false, swedish: false),
            "≈ 20 kr")
        XCTAssertEqual(
            EconomyLocale.overviewAmount(1_250, rounded: true, abbreviated: false, swedish: false),
            "≈ 1 300 kr")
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
            "≈ 1,3 tkr")
        XCTAssertEqual(
            EconomyLocale.overviewAmount(1_250, rounded: true, abbreviated: true, swedish: false),
            "≈ 1.3k kr")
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
