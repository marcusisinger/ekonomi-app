import XCTest
@testable import BudgetFeature

final class CategoryDataMoveTests: XCTestCase {
    private func makeStore() -> (CategoryData, BudgetFeature.Category, BudgetFeature.Category, BudgetFeature.Subcategory) {
        let store = CategoryData()
        let row = BudgetFeature.Subcategory(name: "El", value: 1500, paused: true)
        let source = BudgetFeature.Category(title: "Hem", subcategories: [row, BudgetFeature.Subcategory(name: "Ränta", value: 3000)], categoryType: .expense)
        let destination = BudgetFeature.Category(title: "Övrigt", subcategories: [BudgetFeature.Subcategory(name: "Fritid", value: 500)], categoryType: .expense)
        store.categories = [source, destination]
        return (store, source, destination, row)
    }

    func testMoveAppendsRowToDestinationKeepingState() {
        let (store, source, destination, row) = makeStore()
        store.moveSubcategory(row, from: source.id, to: destination.id)

        XCTAssertEqual(store.categories.first(where: { $0.id == source.id })?.subcategories.map(\.name), ["Ränta"])
        XCTAssertEqual(store.categories.first(where: { $0.id == destination.id })?.subcategories.map(\.name), ["Fritid", "El"])
        XCTAssertTrue(store.categories.first(where: { $0.id == destination.id })?.subcategories.last?.paused ?? false)
    }

    func testMoveToSameCategoryIsNoOp() {
        let (store, source, _, row) = makeStore()
        store.moveSubcategory(row, from: source.id, to: source.id)
        XCTAssertEqual(store.categories.first(where: { $0.id == source.id })?.subcategories.map(\.name), ["El", "Ränta"])
    }

    func testMoveMissingRowOrCategoryIsNoOp() {
        let (store, source, destination, _) = makeStore()
        store.moveSubcategory(BudgetFeature.Subcategory(name: "Ghost", value: 1), from: source.id, to: destination.id)
        store.moveSubcategory(BudgetFeature.Subcategory(name: "Ghost", value: 1), from: UUID(), to: destination.id)
        XCTAssertEqual(store.categories.first(where: { $0.id == source.id })?.subcategories.count, 2)
        XCTAssertEqual(store.categories.first(where: { $0.id == destination.id })?.subcategories.count, 1)
    }
}
