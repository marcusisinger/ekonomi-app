import XCTest
import EconomyKit
@testable import BudgetFeature

final class BudgetLinkedRowTests: XCTestCase {
    func testLinkedCategoryCarriesSourceAndAmount() {
        let values = EconomyValues(netSalaryMonthly: 32_000, loanPaymentMonthly: 14_550)
        let income = linkedCategory(for: .salary, values: values)
        XCTAssertEqual(income.title, "Nettolön")
        XCTAssertEqual(income.categoryType, .income)
        XCTAssertEqual(income.source, .salary)
        XCTAssertEqual(income.sum, 32_000)

        let expense = linkedCategory(for: .loan, values: values)
        XCTAssertEqual(expense.title, "Lånebelopp")
        XCTAssertEqual(expense.categoryType, .expense)
        XCTAssertEqual(expense.source, .loan)
        XCTAssertEqual(expense.sum, -14_550) // expenses sum negative
    }

    func testLinkedCategoryWithUnpublishedValueIsZero() {
        let category = linkedCategory(for: .salary, values: EconomyValues())
        XCTAssertEqual(category.sum, 0)
    }

    func testApplyingLinkedValuesUpdatesLinkedRowsOnly() {
        var manual = Category(title: "Livsmedel", subcategories: [Subcategory(name: "Mat", value: 8000)])
        let linked = linkedCategory(for: .salary, values: EconomyValues(netSalaryMonthly: 32_000))
        let categories = [manual, linked]

        let updated = applyingLinkedValues(categories, to: EconomyValues(netSalaryMonthly: 28_000))

        XCTAssertEqual(updated[0], manual) // untouched
        XCTAssertEqual(updated[1].sum, 28_000)
    }

    func testApplyingLinkedValuesClearsToZeroWhenUnpublished() {
        let linked = linkedCategory(for: .loan, values: EconomyValues(loanPaymentMonthly: 14_550))
        let updated = applyingLinkedValues([linked], to: EconomyValues())
        XCTAssertEqual(updated[0].sum, 0)
        XCTAssertEqual(updated[0].source, .loan) // stays linked
    }

    func testLinkedRowSurvivesCodableRoundTrip() throws {
        let linked = linkedCategory(for: .parentalLeave, values: EconomyValues(parentalLeaveMonthly: 22_000))
        let data = try JSONEncoder().encode([linked])
        let decoded = try JSONDecoder().decode([Category].self, from: data)
        XCTAssertEqual(decoded.first?.source, .parentalLeave)
        XCTAssertEqual(decoded.first?.sum, 22_000)
    }

    func testOldSavedDataWithoutSourceDecodesAsNil() throws {
        // Simulate a category saved before the `source` field existed.
        let json = #"[{"id":"\(UUID().uuidString)","symbol":"house.fill","color":{"r":1,"g":1,"b":1,"a":1},"title":"Hem","subcategories":[{"id":"\(UUID().uuidString)","name":"El","value":1500}],"categoryType":"Utgift"}]"#
        let decoded = try JSONDecoder().decode([Category].self, from: Data(json.utf8))
        XCTAssertNil(decoded.first?.source)
    }
}