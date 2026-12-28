import XCTest
@testable import BudgetFeature

final class CategoryDataMoveTests: XCTestCase {
    private func makeFixture() -> ([BudgetFeature.Category], BudgetFeature.Category, BudgetFeature.Category, BudgetFeature.Subcategory) {
        let row = BudgetFeature.Subcategory(name: "El", value: 1500, paused: true)
        let source = BudgetFeature.Category(title: "Hem", subcategories: [row, BudgetFeature.Subcategory(name: "Ränta", value: 3000)], categoryType: .expense)
        let destination = BudgetFeature.Category(title: "Övrigt", subcategories: [BudgetFeature.Subcategory(name: "Fritid", value: 500)], categoryType: .expense)
        return ([source, destination], source, destination, row)
    }

    func testMoveAppendsRowToDestinationKeepingState() {
        let (categories, source, destination, row) = makeFixture()
        let updated = BudgetData.movingSubcategory(row, from: source.id, to: destination.id, in: categories)

        XCTAssertEqual(updated.first(where: { $0.id == source.id })?.subcategories.map(\.name), ["Ränta"])
        XCTAssertEqual(updated.first(where: { $0.id == destination.id })?.subcategories.map(\.name), ["Fritid", "El"])
        XCTAssertTrue(updated.first(where: { $0.id == destination.id })?.subcategories.last?.paused ?? false)
    }

    func testMoveAcrossTypesKeepsCategoryTypes() {
        var (categories, source, destination, row) = makeFixture()
        categories[1].categoryType = .income
        let updated = BudgetData.movingSubcategory(row, from: source.id, to: destination.id, in: categories)

        XCTAssertEqual(updated.first(where: { $0.id == source.id })?.categoryType, .expense)
        XCTAssertEqual(updated.first(where: { $0.id == destination.id })?.categoryType, .income)
        XCTAssertEqual(updated.first(where: { $0.id == destination.id })?.subcategories.last?.name, "El")
    }

    func testMoveToSameCategoryIsNoOp() {
        let (categories, source, _, row) = makeFixture()
        let updated = BudgetData.movingSubcategory(row, from: source.id, to: source.id, in: categories)
        XCTAssertEqual(updated.first(where: { $0.id == source.id })?.subcategories.map(\.name), ["El", "Ränta"])
    }

    func testMoveMissingRowOrCategoryIsNoOp() {
        let (categories, source, destination, _) = makeFixture()
        let ghost = BudgetData.movingSubcategory(BudgetFeature.Subcategory(name: "Ghost", value: 1), from: source.id, to: destination.id, in: categories)
        let missing = BudgetData.movingSubcategory(BudgetFeature.Subcategory(name: "Ghost", value: 1), from: UUID(), to: destination.id, in: categories)
        XCTAssertEqual(ghost.first(where: { $0.id == source.id })?.subcategories.count, 2)
        XCTAssertEqual(ghost.first(where: { $0.id == destination.id })?.subcategories.count, 1)
        XCTAssertEqual(missing, categories)
    }
}
