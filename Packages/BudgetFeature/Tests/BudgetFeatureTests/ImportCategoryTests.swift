import XCTest
@testable import BudgetFeature

final class ImportCategoryTests: XCTestCase {
    func testImportMovesBlankPlaceholdersToBottomAndSortsLargestFirst() {
        let category = BudgetFeature.Category(
            title: "Boende",
            subcategories: [
                BudgetFeature.Subcategory(name: "", value: 0),
                BudgetFeature.Subcategory(name: "CARDIF NORDI", value: 553),
                BudgetFeature.Subcategory(name: "Ränta", value: 10_350, source: .loan),
                BudgetFeature.Subcategory(name: "ICA", value: 7_331)
            ],
            categoryType: .expense
        )

        let result = preparingImportedCategory(category)

        XCTAssertEqual(result.subcategories.map(\.name), ["Ränta", "ICA", "CARDIF NORDI", ""])
    }

    func testImportKeepsNamedZeroLinkedAndBlankRows() {
        let category = BudgetFeature.Category(
            title: "Boende",
            subcategories: [
                BudgetFeature.Subcategory(name: "", value: 0),
                BudgetFeature.Subcategory(name: "Zero", value: 0),
                BudgetFeature.Subcategory(name: "", value: 0, source: .loan)
            ],
            categoryType: .expense
        )

        let result = preparingImportedCategory(category)

        XCTAssertEqual(result.subcategories.count, 3)
        XCTAssertTrue(result.subcategories.contains { $0.name == "Zero" && $0.value == 0 })
        XCTAssertTrue(result.subcategories.contains { $0.source == .loan })
        XCTAssertTrue(result.subcategories.contains { $0.name.isEmpty && $0.value == 0 && $0.source == nil })
    }

    func testImportSortsEqualAmountsByNameAndKeepsBlankOnlyCategory() {
        let category = BudgetFeature.Category(
            title: "Mat",
            subcategories: [
                BudgetFeature.Subcategory(name: "Beta", value: 100),
                BudgetFeature.Subcategory(name: "alpha", value: 100)
            ],
            categoryType: .expense
        )
        XCTAssertEqual(preparingImportedCategory(category).subcategories.map(\.name), ["alpha", "Beta"])

        let blankOnly = BudgetFeature.Category(
            title: "Mat",
            subcategories: [BudgetFeature.Subcategory(name: "", value: 0)],
            categoryType: .expense
        )
        XCTAssertEqual(preparingImportedCategory(blankOnly).subcategories.count, 1)
        XCTAssertTrue(preparingImportedCategory(blankOnly).subcategories[0].name.isEmpty)
    }
}
