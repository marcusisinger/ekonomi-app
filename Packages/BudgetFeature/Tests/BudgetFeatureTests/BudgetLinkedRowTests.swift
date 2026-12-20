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

    func testLinkedSubcategoryInsideManualCategoryUpdatesOnlyThatRow() {
        let hem = Category(title: "Hem", subcategories: [Subcategory(name: "El", value: 1500)])
        let withLoan = categoryWithLinkedSubcategory(hem, source: .loan, values: EconomyValues(loanPaymentMonthly: 14_550))
        XCTAssertEqual(withLoan.sum, -(1500 + 14_550))
        XCTAssertEqual(withLoan.subcategories.count, 2)

        let updated = applyingLinkedValues([withLoan], to: EconomyValues(loanPaymentMonthly: 12_000))
        XCTAssertEqual(updated[0].subcategories[0].value, 1500) // manual row untouched
        XCTAssertEqual(updated[0].subcategories[1].value, 12_000) // linked row follows store
        XCTAssertTrue(isLinked(.loan, in: updated))
        XCTAssertFalse(isLinked(.salary, in: updated))
    }

    func testOldSavedDataWithoutSourceDecodesAsNil() throws {
        // Simulate a category saved before the `source` field existed:
        // encode one, strip the "source" key, then decode.
        let data = try JSONEncoder().encode(Category(title: "Hem"))
        var obj = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        obj.removeValue(forKey: "source")
        let stripped = try JSONSerialization.data(withJSONObject: obj)
        let decoded = try JSONDecoder().decode(Category.self, from: stripped)
        XCTAssertEqual(decoded.title, "Hem")
        XCTAssertNil(decoded.source)
    }
}