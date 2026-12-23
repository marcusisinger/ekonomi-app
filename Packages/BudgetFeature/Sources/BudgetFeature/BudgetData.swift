import Foundation

/// Platform-independent budget logic, operating on plain `[Category]` values.
/// Kept free of SwiftUI so it compiles and is testable on Linux; the
/// observable store (`CategoryData`) delegates here.
enum BudgetData {
    /// Moves one subcategory row to another category, keeping its name,
    /// amount and pause state. Returns the input unchanged if either
    /// category is missing or the row is not in the source category.
    static func movingSubcategory(_ subcategory: Subcategory, from sourceID: UUID, to destinationID: UUID, in categories: [Category]) -> [Category] {
        guard sourceID != destinationID,
              let sourceIndex = categories.firstIndex(where: { $0.id == sourceID }),
              let destinationIndex = categories.firstIndex(where: { $0.id == destinationID }),
              let rowIndex = categories[sourceIndex].subcategories.firstIndex(where: { $0.id == subcategory.id })
        else { return categories }
        var updated = categories
        let row = updated[sourceIndex].subcategories.remove(at: rowIndex)
        updated[destinationIndex].subcategories.append(row)
        return updated
    }

    /// Manual (unlinked) categories of one type — or all types when
    /// `categoryType` is nil. Linked rows (`source != nil`) are kept.
    static func clearingManual(_ categories: [Category], categoryType: CategoryType? = nil) -> [Category] {
        categories.filter { $0.source != nil || (categoryType != nil && $0.categoryType != categoryType) }
    }

    static func balance(of categories: [Category]) -> Balance {
        Balance(income: sum(of: categories, categoryType: .income),
                expenses: sum(of: categories, categoryType: .expense))
    }

    static func sum(of categories: [Category], categoryType: CategoryType) -> Int {
        categories
            .filter { $0.categoryType == categoryType }
            .reduce(0) { $0 + $1.sum }
    }
}
