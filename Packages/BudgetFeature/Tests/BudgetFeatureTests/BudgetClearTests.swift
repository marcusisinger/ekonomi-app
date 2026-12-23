import XCTest
@testable import BudgetFeature

final class BudgetClearTests: XCTestCase {
    private func manual(_ title: String, _ type: CategoryType) -> BudgetFeature.Category {
        BudgetFeature.Category(title: title, categoryType: type)
    }
    private func linked(_ title: String, _ type: CategoryType) -> BudgetFeature.Category {
        BudgetFeature.Category(title: title, categoryType: type, source: .loan)
    }

    func testClearAllKeepsLinkedRows() {
        let categories = [manual("Hem", .expense), linked("Lånebelopp", .expense), manual("Nettolön", .income)]
        let cleared = BudgetData.clearingManual(categories)
        XCTAssertEqual(cleared.map(\.title), ["Lånebelopp"])
    }

    func testClearIncomeOnly() {
        let categories = [manual("Hem", .expense), manual("Nettolön", .income), linked("Lön", .income)]
        let cleared = BudgetData.clearingManual(categories, categoryType: .income)
        XCTAssertEqual(cleared.map(\.title), ["Hem", "Lön"])
    }

    func testClearExpensesOnly() {
        let categories = [manual("Hem", .expense), manual("Nettolön", .income), linked("Lånebelopp", .expense)]
        let cleared = BudgetData.clearingManual(categories, categoryType: .expense)
        XCTAssertEqual(cleared.map(\.title), ["Nettolön", "Lånebelopp"])
    }
}
