#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

/// What the detail pane shows, mirroring budget-app's Selection enum.
enum Selection: Hashable {
    case category(id: Category.ID)
    case balance(id: Balance.ID)
}

/// Budget module — port of budget-app's CategoryList (Hushållsbudget).
public struct BudgetView: View {
    @StateObject private var categoryData = CategoryData()
    @StateObject private var economy = EconomyStoreModel()
    @State private var didAddDemoRows = false

    public init() {}

    public var body: some View {
        CategoryList(categoryData: categoryData, economy: economy)
            .task {
                categoryData.load()
                addDemoRowsIfNeeded()
                consumeIncomeSnapshots()
                publishBalance()
            }
            .onChange(of: categoryData.categories) {
                categoryData.save()
                publishBalance()
            }
            // Keep linked rows in sync with the shared store; also pick up
            // decoupled income snapshots added from the Lön tab.
            .onChange(of: economy.values) { values in
                consumeIncomeSnapshots()
                let updated = applyingLinkedValues(categoryData.categories, to: values)
                if updated != categoryData.categories {
                    categoryData.categories = updated
                }
            }
    }

    /// Turn queued Lön-tab snapshots into manual (decoupled) income rows.
    private func consumeIncomeSnapshots() {
        for snapshot in EconomyStore.shared.consumeIncomeSnapshots() {
            categoryData.add(snapshotCategory(for: snapshot, existing: categoryData.categories))
        }
    }

    private func publishBalance() {
        EconomyStore.shared.update { $0.budgetBalance = categoryData.getBalance().absolute }
    }

    /// Screenshot/UI-test hook (`-EkSeed`): add one linked income and one linked
    /// expense row so the integrated state is visible without manual tapping.
    private func addDemoRowsIfNeeded() {
        guard !didAddDemoRows,
              EconomyStore.shared.demoSeeded,
              economy.values.netSalaryMonthly != nil else { return }
        didAddDemoRows = true
        for source in [BudgetRowSource.salary, .loan] {
            guard !categoryData.categories.contains(where: { $0.source == source }) else { continue }
            categoryData.add(linkedCategory(for: source, values: economy.values))
        }
    }
}

struct CategoryList: View {
    @State private var columnVisibility =
    NavigationSplitViewVisibility.all
    @ObservedObject var categoryData: CategoryData
    @ObservedObject var economy: EconomyStoreModel
    @State private var isEditingSettings = false
    @State private var isAddingNewCategory = false
    @State private var newCategory = Category()
    /// Source waiting for a category choice when linking from the + menu.
    @State private var pendingLink: BudgetRowSource?

    @State private var selection: Category?
    @State var newSelection: Selection?

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            List(selection: $newSelection) {
                Section(content: {
                    BalanceRow(balance: categoryData.getBalance())
                        .tag(Selection.balance(id: categoryData.getBalance().id))

                    if let suggestion = surplusSuggestion(
                        balance: categoryData.getBalance().absolute,
                        loanPaymentMonthly: economy.values.loanPaymentMonthly
                    ) {
                        SurplusBanner(suggestion: suggestion, targetTab: .skuldfri, targetTitle: "Lån")
                    }
                }, header: {
                    Text("Balans").font(.callout)
                        .foregroundColor(.secondary)
                        .fontWeight(.bold)
                })

                if categoryData.categories.isEmpty {
                    Section {
                        Text("Inga kategorier ännu. Tryck på + för att lägga till en kategori, eller länka din nettolön och dina lån.")
                            .foregroundStyle(.secondary)
                    }
                }

                ForEach(CategoryType.allCases) { typ in
                    Section(content: {
                        ForEach(categoryData.sortedCategories(categoryType: typ)) { $category in
                            CategoryRow(category: category)
                                .tag(Selection.category(id: category.id))
                                .swipeActions {
                                    Button(role: .destructive) {
                                        selection = nil
                                        categoryData.remove(category)
                                    } label: {
                                        Label(EconomyLocale.isSwedish ? "Ta bort" : "Delete", systemImage: "trash")
                                    }
                                }
                        }
                    }, header: {
                        Text(typ.name)
                            .font(.callout)
                            .foregroundColor(.secondary)
                            .fontWeight(.bold)
                    })
                }
            }
            .navigationTitle("Hushållsbudget")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            newCategory = Category(color: ColorOptions.random().rgbaColor)
                            isAddingNewCategory = true
                        } label: {
                            Label("Ny kategori", systemImage: "plus")
                        }

                        Section("Lägg till") {
                            Button {
                                pendingLink = .salary
                            } label: {
                                Label("Nettolön", systemImage: "banknote")
                            }
                            .disabled(economy.values.netSalaryMonthly == nil || isLinked(.salary, in: categoryData.categories))

                            Button {
                                pendingLink = .loan
                            } label: {
                                Label("Lånebelopp", systemImage: "house.fill")
                            }
                            .disabled(economy.values.loanPaymentMonthly == nil || isLinked(.loan, in: categoryData.categories))

                            Button {
                                pendingLink = .parentalLeave
                            } label: {
                                Label("Föräldrapenning", systemImage: "figure.and.child.holdinghands")
                            }
                            .disabled(economy.values.parentalLeaveMonthly == nil || isLinked(.parentalLeave, in: categoryData.categories))
                        }
                    } label: {
                        Image(systemName: "plus")
                    }
                }
                // Same trailing gear as every other tab.
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        SettingsRequester.shared.request()
                    } label: {
                        Image(systemName: "gearshape")
                    }
                }
            }
            .sheet(isPresented: $isAddingNewCategory) {
                NavigationStack {
                    CategoryEditor(category: $newCategory)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Avbryt") {
                                    isAddingNewCategory = false
                                }
                            }
                            ToolbarItem {
                                Button {
                                    categoryData.add(newCategory)
                                    isAddingNewCategory = false
                                } label: {
                                    Text("Lägg till")
                                }
                                .disabled(newCategory.title.isEmpty)
                            }
                        }
                }
            }
            .sheet(item: $pendingLink) { source in
                NavigationStack {
                    LinkCategoryPicker(source: source, economy: economy, categoryData: categoryData) {
                        pendingLink = nil
                    }
                    .navigationTitle("Lägg \(source.displayName) i…")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Avbryt") { pendingLink = nil }
                        }
                    }
                }
            }
            // (The old placeholder settings sheet was replaced by the global
            // Settings screen; the gearshape button above now opens it.)
            // Detta bestämmer vad som händer vid en selection av en cell
        } detail: {
            switch (newSelection) {
            case .balance:
                BalanceView(category: nil, categories: categoryData.categories.filter { $0.categoryType == .expense })
            case .category(let id):
                if let category = categoryData.categories.first(where: { $0.id == id }) {
                    if let categoryBinding = categoryData.getBindingToCategory(category) {
                        CategoryEditor(category: categoryBinding)
                    }
                }
            default:
                Text("Välj en kategori")
            }
        }.navigationSplitViewStyle(.balanced)
    }
}
#endif
#if canImport(SwiftUI)
/// Ask which category a linked amount (loan payment, net salary, parental
/// leave) should live in, instead of always creating a new top-level row.
/// Picking an existing category adds the amount as a linked subcategory of
/// it; picking "Ny kategori" creates a standalone linked row as before.
struct LinkCategoryPicker: View {
    let source: BudgetRowSource
    @ObservedObject var economy: EconomyStoreModel
    @ObservedObject var categoryData: CategoryData
    let onDone: () -> Void

    private var matchingCategories: [Category] {
        categoryData.categories.filter { $0.categoryType == source.categoryType }
    }

    var body: some View {
        List {
            Section {
                Button {
                    categoryData.add(linkedCategory(for: source, values: economy.values))
                    onDone()
                } label: {
                    Label("Ny kategori", systemImage: "plus.circle.fill")
                }
            } footer: {
                Text("Skapar en egen rad för \(source.displayName) (\(source.sourceLabel)).")
            }
            if !matchingCategories.isEmpty {
                Section("Befintliga kategorier") {
                    ForEach(matchingCategories) { category in
                        Button {
                            if let index = categoryData.categories.firstIndex(where: { $0.id == category.id }) {
                                categoryData.categories[index] = categoryWithLinkedSubcategory(category, source: source, values: economy.values)
                            }
                            onDone()
                        } label: {
                            HStack {
                                Image(systemName: category.symbol)
                                Text(category.title)
                                Spacer()
                                Text(source.displayName)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Lägg \(source.displayName) i…")
        .navigationBarTitleDisplayMode(.inline)
    }
}
#endif
