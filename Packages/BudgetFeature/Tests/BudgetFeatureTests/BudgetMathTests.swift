import XCTest
import EconomyKit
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

    func testSavingsCategorySumsPositive() {
        let category = Category(
            title: "Sparande",
            subcategories: [Subcategory(name: "Pension", value: 2000),
                            Subcategory(name: "Buffer", value: 1500)],
            categoryType: .savings)
        XCTAssertEqual(category.sum, 3500)
    }

    func testSavingsAreSeparateFromDisposableBalance() {
        // Saving is a transfer, not spending: `absolute` remains the
        // pre-savings surplus, while `afterSavings` is the disposable headline.
        let categories: [BudgetFeature.Category] = [
            Category(title: "Inkomst", subcategories: [Subcategory(name: "Lön", value: 30_000)], categoryType: .income),
            Category(title: "Utgift", subcategories: [Subcategory(name: "Mat", value: 4_000)], categoryType: .expense),
            Category(title: "Sparande", subcategories: [Subcategory(name: "Pension", value: 3_000)], categoryType: .savings)
        ]
        let balance = BudgetData.balance(of: categories)
        XCTAssertEqual(balance.absolute, 26_000)
        XCTAssertEqual(balance.savings, 3_000)
        XCTAssertEqual(balance.afterSavings, 23_000)
    }

    func testAfterSavingsCanBeNegative() {
        let balance = Balance(income: 10_000, expenses: -8_000, savings: 3_000)
        XCTAssertEqual(balance.absolute, 2_000)
        XCTAssertEqual(balance.afterSavings, -1_000)
    }

    func testExpensesExcludingLoansExcludesSavingsRows() {
        let categories: [BudgetFeature.Category] = [
            Category(title: "Utgift", subcategories: [Subcategory(name: "Mat", value: 4_000)], categoryType: .expense),
            Category(title: "Sparande", subcategories: [Subcategory(name: "Pension", value: 3_000)], categoryType: .savings)
        ]
        XCTAssertEqual(BudgetData.expensesExcludingLoans(of: categories), -4_000)
    }

    func testExpensesExcludingLoansExcludesWholeCategoriesAndLegacyRows() {
        let loanID = UUID()
        let categories: [BudgetFeature.Category] = [
            BudgetFeature.Category(
                title: "Bostadslån",
                subcategories: [BudgetFeature.Subcategory(name: "Legacy loan row", value: 12_000)],
                categoryType: .expense,
                source: .loan,
                sourceLoanID: loanID),
            BudgetFeature.Category(
                title: "Hem",
                subcategories: [
                    BudgetFeature.Subcategory(name: "Legacy linked row", value: 3_000, sourceLoanID: loanID),
                    BudgetFeature.Subcategory(name: "Mat", value: 4_000)
                ],
                categoryType: .expense)
        ]
        XCTAssertEqual(BudgetData.expensesExcludingLoans(of: categories), -4_000)
    }

    func testBalanceAbsoluteAndFraction() {
        let balance = Balance(income: 30000, expenses: -24000)
        XCTAssertEqual(balance.absolute, 6000)
        XCTAssertEqual(balance.fraction, 0.2, accuracy: 0.0001)
    }

    func testMonthProgressCountsDaysInMonth() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        let feb = calendar.date(from: DateComponents(year: 2026, month: 2, day: 15))!
        let p = monthProgress(for: feb, calendar: calendar)
        XCTAssertEqual(p.day, 15)
        XCTAssertEqual(p.daysInMonth, 28) // 2026 is not a leap year
        let jan = calendar.date(from: DateComponents(year: 2026, month: 1, day: 31))!
        XCTAssertEqual(monthProgress(for: jan, calendar: calendar).daysInMonth, 31)
    }

    func testBalanceWithZeroIncome() {
        let balance = Balance(income: 0, expenses: -100)
        XCTAssertEqual(balance.absolute, -100)
        XCTAssertEqual(balance.fraction, 0)
    }

    // MARK: - Fields added for the UI port (id / symbol / color)

    func testCategoryDefaultsHaveRandomSymbolFromSharedList() {
        let category = Category(title: "Test")
        XCTAssertTrue(CategorySymbols.symbolNames.contains(category.symbol),
                      "Default symbol should come from the shared symbol list")
    }

    func testSubcategoryIdentityIsStableAndUnique() {
        let a = Subcategory(name: "El", value: 100)
        let b = Subcategory(name: "El", value: 100)
        XCTAssertNotEqual(a.id, b.id)
        XCTAssertEqual(a, a)
    }

    func testRGBAColorCodableRoundTrip() throws {
        let color = RGBAColor(r: 0.2, g: 0.4, b: 0.6, a: 1.0)
        let data = try JSONEncoder().encode(color)
        let decoded = try JSONDecoder().decode(RGBAColor.self, from: data)
        XCTAssertEqual(decoded, color)
    }

    func testCategoryCodableRoundTripKeepsSymbolAndColor() throws {
        let category = Category(symbol: "house.fill",
                                color: RGBAColor(r: 0, g: 0, b: 1, a: 1),
                                title: "Hem",
                                subcategories: [Subcategory(name: "El", value: 1500)])
        let data = try JSONEncoder().encode(category)
        let decoded = try JSONDecoder().decode(Category.self, from: data)
        XCTAssertEqual(decoded.symbol, "house.fill")
        XCTAssertEqual(decoded.color, RGBAColor(r: 0, g: 0, b: 1, a: 1))
        XCTAssertEqual(decoded.sum, -1500)
    }

    func testCategoryTypeDisplayNames() {
        XCTAssertEqual(CategoryType.income.name, "Inkomst")
        XCTAssertEqual(CategoryType.expense.name, "Utgift")
        XCTAssertEqual(CategoryType.savings.name, "Sparande")
        XCTAssertEqual(CategoryType.allCases.count, 3)
    }

    func testPausedRowExcludedFromSumButKept() {
        var category = Category(title: "Inkomst",
                                subcategories: [Subcategory(name: "Lön", value: 28000),
                                                Subcategory(name: "Bidrag", value: 1500, paused: true)],
                                categoryType: .income)
        XCTAssertEqual(category.sum, 28000)
        XCTAssertEqual(category.subcategories.count, 2)
        category.subcategories[1].paused = false
        XCTAssertEqual(category.sum, 29500)
    }

    func testDuplicatingKeepsDataNewIdentity() {
        let original = Subcategory(name: "Lön", value: 28000)
        let copy = duplicating(original)
        XCTAssertNotEqual(copy.id, original.id)
        XCTAssertEqual(copy.value, 28000)
        XCTAssertTrue(copy.name.hasPrefix("Lön"))
        XCTAssertNotEqual(copy.name, original.name)
    }

    func testRemovingBlankSubcategoriesKeepsRealRowsAndOneBlank() {
        let category = Category(title: "Hem",
                                subcategories: [Subcategory(name: "El", value: 1500),
                                                Subcategory(name: "", value: 0)],
                                categoryType: .expense)
        XCTAssertEqual(removingBlankSubcategories(category).subcategories.count, 1)
        let onlyBlank = Category(title: "Hem",
                                 subcategories: [Subcategory(name: "", value: 0)],
                                 categoryType: .expense)
        XCTAssertEqual(removingBlankSubcategories(onlyBlank).subcategories.count, 1)
        let zeroNamed = Category(title: "Hem",
                                 subcategories: [Subcategory(name: "El", value: 0)],
                                 categoryType: .expense)
        XCTAssertEqual(removingBlankSubcategories(zeroNamed).subcategories.count, 1)
    }
}
