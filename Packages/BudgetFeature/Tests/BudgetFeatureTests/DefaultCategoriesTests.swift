import XCTest
@testable import BudgetFeature

final class DefaultCategoriesTests: XCTestCase {

    func testBankCategoryAliasMapsToDefault() {
        XCTAssertEqual(DefaultCategories.matching(bankCategory: "Hyra", payee: "HYRESVÄRDEN AB", type: .expense)?.key, "boende")
        XCTAssertEqual(DefaultCategories.matching(bankCategory: "Livsmedel", payee: "ICA", type: .expense)?.key, "livsmedel")
        XCTAssertEqual(DefaultCategories.matching(bankCategory: "Personförsäkringar", payee: "AKADEMikerFÖ", type: .expense)?.key, "forsakringar")
        XCTAssertEqual(DefaultCategories.matching(bankCategory: "Övriga utgifter", payee: "Backblaze Inc", type: .expense)?.key, "ovrigt")
        XCTAssertEqual(DefaultCategories.matching(bankCategory: "Lön", payee: "ARBETSGIVARE", type: .income)?.key, "lon")
    }

    func testPayeeKeywordsWorkWithoutBankCategory() {
        // Exports with no category column at all.
        XCTAssertEqual(DefaultCategories.matching(bankCategory: nil, payee: "ICA STHLM", type: .expense)?.key, "livsmedel")
        XCTAssertEqual(DefaultCategories.matching(bankCategory: nil, payee: "TELE2 AB", type: .expense)?.key, "telefon")
        XCTAssertEqual(DefaultCategories.matching(bankCategory: nil, payee: "SHELL STHLM", type: .expense)?.key, "transport")
        XCTAssertEqual(DefaultCategories.matching(bankCategory: nil, payee: "H&M STHLM", type: .expense)?.key, "klader")
        XCTAssertEqual(DefaultCategories.matching(bankCategory: nil, payee: "FOLKSAM", type: .expense)?.key, "forsakringar")
    }

    func testShortKeywordsDoNotMatchInsideWords() {
        // "IF" must not fire on words merely containing those letters.
        XCTAssertNil(DefaultCategories.matching(bankCategory: nil, payee: "DIFFUSION AB", type: .expense))
        XCTAssertEqual(DefaultCategories.matching(bankCategory: nil, payee: "IF SKÅNE", type: .expense)?.key, "forsakringar")
    }

    func testUnknownPayeeHasNoMatchAndFallsBackToGeneric() {
        XCTAssertNil(DefaultCategories.matching(bankCategory: nil, payee: "Backblaze Inc", type: .expense))
        XCTAssertEqual(DefaultCategories.generic(for: .expense)?.key, "ovrigt")
        XCTAssertEqual(DefaultCategories.generic(for: .income)?.key, "ovrig-inkomst")
    }

    func testMatchingRespectsType() {
        XCTAssertNil(DefaultCategories.matching(bankCategory: "Lön", payee: "X", type: .expense))
        XCTAssertNil(DefaultCategories.matching(bankCategory: "Hyra", payee: "X", type: .income))
    }

    func testSentinelRoundTrip() {
        for def in DefaultCategories.all {
            let sentinel = DefaultCategories.sentinelID(forKey: def.key)
            XCTAssertNotNil(sentinel)
            XCTAssertEqual(DefaultCategories.defaultKey(forSentinel: sentinel!), def.key)
        }
        XCTAssertNil(DefaultCategories.sentinelID(forKey: "nope"))
    }

    func testDefaultCategoryCarriesIconAndColor() {
        guard let def = DefaultCategories.def(forKey: "boende") else { XCTFail(); return }
        let category = DefaultCategories.category(for: def)
        XCTAssertEqual(category.symbol, "house.fill")
        XCTAssertEqual(category.color, def.color)
        XCTAssertEqual(category.categoryType, .expense)
        XCTAssertTrue(category.subcategories.allSatisfy { $0.name.isEmpty && $0.value == 0 })
    }

    func testTitleMatchesFoldsCaseDiacriticsAndSpacing() {
        XCTAssertTrue(DefaultCategories.titleMatches("Övriga utgifter", "övriga  utgifter"))
        XCTAssertFalse(DefaultCategories.titleMatches("Boende", "Livsmedel"))
    }

    func testMissingExcludesAlreadyPresent() {
        let present = DefaultCategories.category(for: DefaultCategories.def(forKey: "boende")!)
        let missing = DefaultCategories.missing(from: [present], type: .expense)
        XCTAssertFalse(missing.contains { $0.key == "boende" })
        XCTAssertTrue(missing.contains { $0.key == "livsmedel" })
        XCTAssertFalse(missing.contains { $0.type == .income })
    }

    func testInitialChoiceReusesExistingDefaultCategory() {
        let food = DefaultCategories.category(for: DefaultCategories.def(forKey: "livsmedel")!)
        let choice = DefaultCategories.initialChoice(
            bankCategory: "Mat", payee: "Till Matkonto", type: .expense, existing: [food])
        XCTAssertEqual(choice, food.id)
    }

    func testInitialChoiceReusesExistingGenericCategory() {
        let other = DefaultCategories.category(for: DefaultCategories.def(forKey: "ovrigt")!)
        let examples = [("Mat & dryck", "Till Matkonto"), ("Sparande & placeringar", "Till Närtid")]
        for (bankCategory, payee) in examples {
            let choice = DefaultCategories.initialChoice(
                bankCategory: bankCategory, payee: payee, type: .expense, existing: [other])
            XCTAssertEqual(choice, other.id)
        }
    }
}
