#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

/// Observable store for budget categories, ported from budget-app's CategoryData.
final class CategoryData: ObservableObject {
    @Published var categories: [Category] = [
        Category(symbol: "house.fill",
                 color: Color.blue.rgbaColor,
                 title: "Hem",
                 subcategories: [
                    Subcategory(name: "Ränta", value: 3000),
                    Subcategory(name: "Amortering", value: 6000),
                    Subcategory(name: "Avgift Brf", value: 6000),
                    Subcategory(name: "El", value: 1500)
                 ]
                ),
        Category(symbol: "basket.fill",
                 color: Color.yellow.rgbaColor,
                 title: "Livsmedel",
                 subcategories: [
                    Subcategory(name: "Matbutik", value: 8000),
                    Subcategory(name: "Restaurang", value: 1000)
                 ]
                ),
        Category(symbol: "car.fill",
                 color: Color.red.rgbaColor,
                 title: "Transport",
                 subcategories: [
                    Subcategory(name: "Billån", value: 2500),
                    Subcategory(name: "Bensin", value: 800)
                 ]
                ),
        Category(symbol: "banknote.fill",
                 color: Color.green.rgbaColor,
                 title: "Lön",
                 subcategories: [
                    Subcategory(name: "Kalle", value: 20000),
                    Subcategory(name: "Molly", value: 23000),
                 ],
                 categoryType: .income
                )
    ]

    func add(_ category: Category) {
        categories.append(category)
    }

    func remove(_ category: Category) {
        categories.removeAll { $0.id == category.id }
    }

    /// Moves one subcategory row to another category, keeping its name,
    /// amount and pause state. No-op if either category is missing or the
    /// row is not in the source category.
    func moveSubcategory(_ subcategory: Subcategory, from sourceID: UUID, to destinationID: UUID) {
        guard sourceID != destinationID,
              let sourceIndex = categories.firstIndex(where: { $0.id == sourceID }),
              let destinationIndex = categories.firstIndex(where: { $0.id == destinationID }),
              let rowIndex = categories[sourceIndex].subcategories.firstIndex(where: { $0.id == subcategory.id })
        else { return }
        let row = categories[sourceIndex].subcategories.remove(at: rowIndex)
        categories[destinationIndex].subcategories.append(row)
    }

    func getBalance() -> Balance {
        return Balance(income: getSumOfCategories(categoryType: .income),
                       expenses: getSumOfCategories(categoryType: .expense))
    }

    func getSumOfCategories(categoryType: CategoryType) -> Int {
        return self.categories
            .filter { $0.categoryType == categoryType }
            .reduce(0) { $0 + $1.sum }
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
            print("Failed to load from file. Example data used")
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