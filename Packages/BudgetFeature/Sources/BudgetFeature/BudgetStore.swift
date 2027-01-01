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

    /// Clears manual (unlinked) categories — one type, or all when `nil`.
    /// Linked rows (`source != nil`) follow Lön/Lån and are kept.
    func removeManualCategories(categoryType: CategoryType? = nil) {
        categories = BudgetData.clearingManual(categories, categoryType: categoryType)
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
    private var loadError: Error?

    private static func fileURL(householdID: UUID?) -> URL {
        HouseholdDataFiles.url(in: HouseholdDataFiles.documentDirectory, kind: .categories, householdID: householdID)
    }

    /// Loads the categories for one household. On first load after the
    /// household-partitioning upgrade the legacy global `categories.data`
    /// is claimed by this household (see HouseholdDataFiles).
    func load(householdID: UUID? = nil) {
        self.householdID = householdID
        loadError = nil
        // A household switch must not reuse rows from the previous load.
        categories = []
        if let householdID {
            HouseholdDataFiles.migrateLegacyIfNeeded(kind: .categories, householdID: householdID, in: HouseholdDataFiles.documentDirectory)
        }
        do {
            let data = try Data(contentsOf: CategoryData.fileURL(householdID: householdID))
            categories = try JSONDecoder().decode([Category].self, from: data)
            print("Categories loaded: \(categories.count)")
        } catch {
            let url = CategoryData.fileURL(householdID: householdID)
            if FileManager.default.fileExists(atPath: url.path) {
                do {
                    let backup = try HouseholdDataFiles.preserveCorruptFile(at: url)
                    print("Preserved corrupt categories at \(backup.path)")
                } catch {
                    loadError = error
                }
            }
            print("No saved categories; starting empty")
        }
    }

    func save() {
        guard loadError == nil else {
            print("Unable to save while the corrupt categories file is preserved")
            return
        }
        do {
            let data = try JSONEncoder().encode(categories)
            try data.write(to: CategoryData.fileURL(householdID: householdID), options: [.atomic, .completeFileProtection])
            print("Categories saved")
        } catch {
            print("Unable to save")
        }
    }
}

/// Publishes budget totals for a household without opening the Budget tab,
/// so Hem shows real numbers on launch instead of waiting for BudgetView.
/// Read-only: applies the same pure transforms BudgetView applies before
/// publishing, but never saves or consumes income snapshots. BudgetView
/// re-publishes with its full pipeline when it appears.
public enum BudgetTotals {
    public static func publish(householdID: UUID?) {
        let data = CategoryData()
        data.load(householdID: householdID)
        var categories = data.categories
        if !StoreManager.shared.isPro {
            // Freeze Pro links when the app reads a household in the free tier.
            // Persist the unlinked rows so Home and Budget use the same values.
            categories = unlinkingProRows(decouplingSalaryRows(categories))
            if categories != data.categories {
                data.categories = categories
                data.save()
            }
        }
        publish(categories: categories)
    }

    /// Publish the same snapshot whether the caller loaded categories from
    /// disk (Home) or is editing them (Budget).
    public static func publish(categories: [Category]) {
        let snapshot = budgetSnapshotRows(categories, values: EconomyStore.shared.values)
        let balance = BudgetData.balance(of: snapshot)
        EconomyStore.shared.update {
            $0.budgetBalance = balance.afterSavings
            $0.budgetIncome = balance.income
            $0.budgetExpenses = balance.expenses
            $0.budgetExpensesExcludingLoans = BudgetData.expensesExcludingLoans(of: snapshot)
            $0.budgetSavings = BudgetData.savings(of: snapshot)
            $0.incomePersonIDs = incomePersonIDs(in: snapshot)
        }
    }
}
#endif
