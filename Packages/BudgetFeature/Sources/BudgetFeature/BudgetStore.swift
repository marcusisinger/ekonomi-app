#if canImport(SwiftUI)
import SwiftUI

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

    private static func getCategoriesFileURL() throws -> URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("categories.data")
    }

    func load() {
        do {
            let fileURL = try CategoryData.getCategoriesFileURL()
            let data = try Data(contentsOf: fileURL)
            categories = try JSONDecoder().decode([Category].self, from: data)
            print("Categories loaded: \(categories.count)")
        } catch {
            print("Failed to load from file. Example data used")
        }
    }

    func save() {
        do {
            let fileURL = try CategoryData.getCategoriesFileURL()
            let data = try JSONEncoder().encode(categories)
            try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
            print("Categories saved")
        } catch {
            print("Unable to save")
        }
    }
}
#endif