#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

/// Observable store for budget categories. Data logic delegates to
/// `BudgetData` (Foundation-only, Linux-testable); this type owns the
/// `@Published` storage, `Binding` helpers and file persistence.
final class CategoryData: ObservableObject {
    @Published var categories: [Category] = []

    func add(_ category: Category) {
        categories.append(category)
    }

    func remove(_ category: Category) {
        categories.removeAll { $0.id == category.id }
    }

    func moveSubcategory(_ subcategory: Subcategory, from sourceID: UUID, to destinationID: UUID) {
        categories = BudgetData.movingSubcategory(subcategory, from: sourceID, to: destinationID, in: categories)
    }

    func getBalance() -> Balance {
        BudgetData.balance(of: categories)
    }

    func getSumOfCategories(categoryType: CategoryType) -> Int {
        BudgetData.sum(of: categories, categoryType: categoryType)
    }

    func sortedCategories(categoryType: CategoryType) -> Binding<[Category]> {
        Binding<[Category]>(
            get: {
                self.categories
                    .filter { $0.categoryType == categoryType }
                    .sorted { categoryType == .expense ? $0.sum < $1.sum : $0.sum > $1.sum }
            },
            set: { cats in
                for cat in cats {
                    if let index = self.categories.firstIndex(where: { $0.id == cat.id }) {
                        self.categories[index] = cat
                    }
                }
            }
        )
    }

    func getBindingToCategory(_ category: Category) -> Binding<Category>? {
        Binding<Category>(
            get: {
                guard let index = self.categories.firstIndex(where: { $0.id == category.id }) else { return Category() }
                return self.categories[index]
            },
            set: { category in
                guard let index = self.categories.firstIndex(where: { $0.id == category.id }) else { return }
                self.categories[index] = category
            }
        )
    }

    /// The household this store currently holds, set by `load(householdID:)`. `save()` writes back to the same household's file.
    private var householdID: UUID?

    private static func fileURL(householdID: UUID?) -> URL {
        HouseholdDataFiles.url(in: HouseholdDataFiles.documentDirectory, kind: .categories, householdID: householdID)
    }

    /// Loads the categories for one household. On first load after the
    /// household-partitioning upgrade the legacy global `categories.data`
    /// is claimed by this household (see HouseholdDataFiles).
    func load(householdID: UUID? = nil) {
        self.householdID = householdID
        if let householdID {
            HouseholdDataFiles.migrateLegacyIfNeeded(kind: .categories, householdID: householdID, in: HouseholdDataFiles.documentDirectory)
        }
        do {
            let data = try Data(contentsOf: CategoryData.fileURL(householdID: householdID))
            categories = try JSONDecoder().decode([Category].self, from: data)
            print("Categories loaded: \(categories.count)")
        } catch {
            print("No saved categories; starting empty")
        }
    }

    func save() {
        do {
            let data = try JSONEncoder().encode(categories)
            try data.write(to: CategoryData.fileURL(householdID: householdID), options: [.atomic, .completeFileProtection])
            print("Categories saved")
        } catch {
            print("Unable to save")
        }
    }
}
#endif
