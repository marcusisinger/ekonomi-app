import XCTest
@testable import BudgetFeature

final class BudgetMathTests: XCTestCase {
    func testExpenseCategorySumsNegative() {
        let category = Category(
            title: "Hem",
            subcategories: [Subcategory(name: "Lån", value: 3000),
                            Subcategory(name: "El", value: 1500)],
            categoryType: .expense)
        XCTAssertEqual(category.sum, -4500)
    }

    func testIncomeCategorySumsPositive() {
        let category = Category(
            title: "Inkomst",
            subcategories: [Subcategory(name: "Lön", value: 28000),
                            Subcategory(name: "Bidrag", value: 1500)],
            categoryType: .income)
        XCTAssertEqual(category.sum, 29500)
    }

    func testBalanceAbsoluteAndFraction() {
        let balance = Balance(income: 30000, expenses: -24000)
        XCTAssertEqual(balance.absolute, 6000)
        XCTAssertEqual(balance.fraction, 0.2, accuracy: 0.0001)
    }

    func testBalanceWithZeroIncome() {
        let balance = Balance(income: 0, expenses: -100)
        XCTAssertEqual(balance.absolute, -100)
        XCTAssertEqual(balance.fraction, 0)
    }
}