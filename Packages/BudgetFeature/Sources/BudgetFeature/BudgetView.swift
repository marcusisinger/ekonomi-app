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
                publishBalance()
            }
            .onChange(of: categoryData.categories) {
                categoryData.save()
                publishBalance()
            }
            // Keep linked rows in sync with the shared store.
            .onChange(of: economy.values) { values in
                let updated = applyingLinkedValues(categoryData.categories, to: values)
                if updated != categoryData.categories {
                    categoryData.categories = updated
                }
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
                        SurplusBanner(suggestion: suggestion, targetTab: .skuldfri, targetTitle: "Skuldfri")
                    }
                }, header: {
                    Text("Balans").font(.callout)
                        .foregroundColor(.secondary)
                        .fontWeight(.bold)
                })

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
                                        Label("Delete", systemImage: "trash")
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
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        isEditingSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                }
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
                                categoryData.add(linkedCategory(for: .salary, values: economy.values))
                            } label: {
                                Label("Nettolön", systemImage: "banknote")
                            }
                            .disabled(economy.values.netSalaryMonthly == nil)

                            Button {
                                categoryData.add(linkedCategory(for: .loan, values: economy.values))
                            } label: {
                                Label("Lånebelopp", systemImage: "house.fill")
                            }
                            .disabled(economy.values.loanPaymentMonthly == nil)

                            Button {
                                categoryData.add(linkedCategory(for: .parentalLeave, values: economy.values))
                            } label: {
                                Label("Föräldrapenning", systemImage: "figure.and.child.holdinghands")
                            }
                            .disabled(economy.values.parentalLeaveMonthly == nil)
                        }
                    } label: {
                        Image(systemName: "plus")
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
            .sheet(isPresented: $isEditingSettings) {
                NavigationStack {
                    Form {
                        HStack {
                            Toggle(isOn: $isEditingSettings) {
                                Text("Example")
                            }
                        }
                    }
                    .navigationTitle("Inställningar")
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Klar") {
                                isEditingSettings = false
                            }
                        }
                    }
                }
            }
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