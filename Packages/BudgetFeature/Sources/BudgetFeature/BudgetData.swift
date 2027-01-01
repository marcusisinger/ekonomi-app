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

    /// Removes manual rows of one type — or all types when `categoryType`
    /// is nil. Linked subcategories are kept, and a manual category is
    /// removed when no linked rows remain. Whole linked categories are
    /// retained, including legacy rows without a subcategory source.
    static func clearingManual(_ categories: [Category], categoryType: CategoryType? = nil) -> [Category] {
        categories.compactMap { category in
            guard categoryType == nil || category.categoryType == categoryType else {
                return category
            }
            let linkedRows = category.subcategories.filter { $0.source != nil }
            if !linkedRows.isEmpty {
                var updated = category
                updated.subcategories = linkedRows
                return updated
            }
            if category.source != nil {
                // Older whole-category links did not mark each subcategory.
                // Keep the category and its first legacy row.
                var updated = category
                if !updated.subcategories.isEmpty {
                    updated.subcategories = [updated.subcategories[0]]
                }
                return updated
            }
            return nil
        }
    }

    static func balance(of categories: [Category]) -> Balance {
        Balance(income: sum(of: categories, categoryType: .income),
                expenses: sum(of: categories, categoryType: .expense),
                savings: savings(of: categories))
    }

    /// Monthly savings total (positive), paused rows excluded. Savings
    /// are a transfer, not spending, so this never enters `balance`
    /// totals as an expense — it is published separately for the
    /// simulation and the Hem savings view.
    static func savings(of categories: [Category]) -> Int {
        sum(of: categories, categoryType: .savings)
    }

    static func sum(of categories: [Category], categoryType: CategoryType) -> Int {
        categories
            .filter { $0.categoryType == categoryType }
            .reduce(0) { $0 + $1.sum }
    }

    /// Monthly expense total excluding loan-linked rows (negative by
    /// convention, matching `Category.sum`). The future simulation
    /// inflates these with inflation and takes loan payments from the
    /// loan schedule instead, so loans are never double-counted.
    static func expensesExcludingLoans(of categories: [Category]) -> Int {
        categories
            .filter { $0.categoryType == .expense && $0.source != .loan && $0.sourceLoanID == nil }
            .flatMap(\.subcategories)
            .filter { !$0.isPaused && $0.source != .loan && $0.sourceLoanID == nil }
            .reduce(0) { $0 - $1.value }
    }
}
