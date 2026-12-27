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
    @ObservedObject private var householdStore = HouseholdStore.shared
    @State private var didAddDemoRows = false

    public init() {}

    public var body: some View {
        CategoryList(categoryData: categoryData, economy: economy)
            .task { loadCategories(firstLoad: true) }
            // Budget is stored per household; switching households reloads
            // the new household's categories. Pending snapshots are household-scoped.
            .onChange(of: householdStore.selectedHouseholdID) { loadCategories(firstLoad: false) }
            .onChange(of: categoryData.categories) {
                // Adding/removing a parental-leave link must pause/unpause
                // the person's salary right away, not only on relaunch or
                // the next store publish. Suppression is idempotent, so
                // assigning its result cannot loop.
                let suppressed = applyingParentalLeaveSuppression(categoryData.categories, to: economy.values)
                if suppressed != categoryData.categories { categoryData.categories = suppressed }
                categoryData.save()
                publishBalance()
            }
            // Keep linked rows in sync with the shared store; also pick up
            // decoupled income snapshots added from the Lön tab.
            .onChange(of: economy.values) { _, values in
                consumeIncomeSnapshots()
                var updated = applyingLinkedValues(categoryData.categories, to: values)
                updated = applyingParentalLeaveSuppression(updated, to: values)
                if updated != categoryData.categories {
                    categoryData.categories = updated
                }
            }
    }

    /// Loads the selected household's categories and republish the balance.
    /// The one-time transforms (decoupling, snapshot normalization) run on
    /// every load; demo rows and pending income snapshots only on first load.
    private func loadCategories(firstLoad: Bool) {
        categoryData.load(householdID: householdStore.selectedHouseholdID)
        // Freeze any pre-existing live salary link (see decouplingSalaryRows).
        let decoupled = decouplingSalaryRows(categoryData.categories)
        if decoupled != categoryData.categories { categoryData.categories = decoupled }
        // Split old "Nettolön — Marcus" snapshot rows into type + person.
        let normalized = normalizingSnapshotRows(categoryData.categories)
        if normalized != categoryData.categories { categoryData.categories = normalized }
        if firstLoad {
            addDemoRowsIfNeeded()
            consumeIncomeSnapshots()
        }
        let suppressed = applyingParentalLeaveSuppression(categoryData.categories, to: economy.values)
        if suppressed != categoryData.categories { categoryData.categories = suppressed }
        publishBalance()
    }

    /// Turn queued Lön-tab snapshots into manual (decoupled) income rows,
    /// one category per income type, one subcategory per person.
    private func consumeIncomeSnapshots() {
        var updated = categoryData.categories
        for snapshot in EconomyStore.shared.consumeIncomeSnapshots(for: householdStore.selectedHouseholdID) {
            updated = mergingSnapshot(snapshot, into: updated)
        }
        if updated != categoryData.categories { categoryData.categories = updated }
    }

    private func publishBalance() {
        let balance = categoryData.getBalance()
        EconomyStore.shared.update {
            $0.budgetBalance = balance.absolute
            $0.budgetIncome = balance.income
            $0.budgetExpenses = balance.expenses
            $0.budgetExpensesExcludingLoans = BudgetData.expensesExcludingLoans(of: categoryData.categories)
            $0.budgetSavings = BudgetData.savings(of: categoryData.categories)
            $0.incomePersonIDs = incomePersonIDs(in: categoryData.categories)
        }
    }

    /// Screenshot/UI-test hook (`-EkSeed`): add one linked income and one linked
    /// expense row so the integrated state is visible without manual tapping.
    private func addDemoRowsIfNeeded() {
        guard !didAddDemoRows, EconomyStore.shared.demoSeeded else { return }
        didAddDemoRows = true
        // Demo categories (previously the store's first-launch defaults) so
        // screenshots/UI tests have rows to exercise. Only under -EkSeed.
        if categoryData.categories.isEmpty {
            categoryData.categories = [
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
                        ),
                Category(symbol: "piggybank",
                         color: Color.purple.rgbaColor,
                         title: "Sparande",
                         subcategories: [
                            Subcategory(name: "Pension", value: 2000),
                            Subcategory(name: "Buffer", value: 1500),
                         ],
                         categoryType: .savings
                        )
            ]
        }
        // Salary is decoupled: seed it as a frozen snapshot row, not a live link.
        // (No live net-salary value is published; the demo amount is fixed.)
        if !categoryData.categories.contains(where: { $0.title == "Lön" || $0.title == "Nettolön" }),
           let householdID = householdStore.selectedHouseholdID,
           let member = householdStore.selectedMember {
            categoryData.categories = mergingSnapshot(
                .init(amount: 32_000, title: "Lön — \(member.name)",
                      householdID: householdID, memberID: member.id),
                into: categoryData.categories)
        }
        if let firstLoan = economy.values.loanPayments.first,
           !isLinkedLoan(firstLoan.id, in: categoryData.categories) {
            categoryData.add(linkedCategory(for: .loan, values: economy.values, loanID: firstLoan.id))
        }
    }
}

struct CategoryList: View {
    @State private var columnVisibility =
    NavigationSplitViewVisibility.all
    @ObservedObject var categoryData: CategoryData
    @ObservedObject var economy: EconomyStoreModel

    @State private var selection: Category?
    @State var newSelection: Selection?
    /// Initial value for the add-category sheet. The sheet owns its own
    /// draft from this, so pre-filling a default category's title also
    /// enables the confirm button — sharing a @State here made the
    /// toolbar capture the empty title at presentation.
    @State private var addCategoryInitial: Category?
    /// Source waiting for a category choice when linking from the + menu.
    @State private var pendingLink: BudgetRowSource?
    @State private var showPaywall = false
    @State private var showStatementImport = false
    @State private var showClearBudget = false
    @ObservedObject private var store = StoreManager.shared
    @ObservedObject private var householdStore = HouseholdStore.shared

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
                        SurplusBanner(suggestion: suggestion, targetTab: .skuldfri, targetTitle: EconomyLocale.isSwedish ? "Lån" : "Loans")
                    }
                }, header: {
                    Text(EconomyLocale.isSwedish ? "Balans" : "Balance").font(.callout)
                        .foregroundColor(.secondary)
                        .fontWeight(.bold)
                })

                if categoryData.categories.isEmpty {
                    Section {
                        Text(EconomyLocale.isSwedish
                             ? "Inga kategorier ännu. Tryck på + för att lägga till en kategori, eller länka din nettolön och dina lån."
                             : "No categories yet. Tap + to add a category, or link your net salary and your loans.")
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
                                        // Removing a parental-leave link must
                                        // immediately un-pause that person's salary.
                                        let restored = applyingParentalLeaveSuppression(categoryData.categories, to: economy.values)
                                        if restored != categoryData.categories { categoryData.categories = restored }
                                    } label: {
                                        Label(EconomyLocale.isSwedish ? "Ta bort" : "Delete", systemImage: "trash")
                                    }
                                }
                        }
                    }, header: {
                        Text(typ.displayName)
                            .font(.callout)
                            .foregroundColor(.secondary)
                            .fontWeight(.bold)
                    })
                }

                if !manualCategories.isEmpty {
                    Section {
                        Button(role: .destructive) {
                            showClearBudget = true
                        } label: {
                            Label(EconomyLocale.isSwedish ? "Rensa budget…" : "Clear budget…", systemImage: "trash")
                        }
                    } footer: {
                        Text(EconomyLocale.isSwedish
                             ? "Tar bort manuella kategorier. Länkade rader från Lön och Lån behålls."
                             : "Removes manual categories. Linked rows from Salary and Loans are kept.")
                    }
                }
            }
            // Real navigation bar (title = tab, subtitle = household);
            // the + menu lives in the toolbar instead of a hand-rolled header.
            .navigationTitle(EconomyLocale.isSwedish ? "Budget" : "Budget")
            .navSubtitle(householdSubtitle)
            .toolbar {
                ToolbarItem(placement: .primaryAction) { addMenu }
            }
            .confirmationDialog(EconomyLocale.isSwedish ? "Rensa budget" : "Clear budget",
                                isPresented: $showClearBudget) {
                Button(EconomyLocale.isSwedish
                       ? "Rensa inkomster (\(manualIncomeCount))"
                       : "Clear income (\(manualIncomeCount))", role: .destructive) {
                    categoryData.removeManualCategories(categoryType: .income)
                }
                Button(EconomyLocale.isSwedish
                       ? "Rensa utgifter (\(manualExpenseCount))"
                       : "Clear expenses (\(manualExpenseCount))", role: .destructive) {
                    categoryData.removeManualCategories(categoryType: .expense)
                }
                Button(EconomyLocale.isSwedish
                       ? "Rensa allt (\(manualCategories.count))"
                       : "Clear all (\(manualCategories.count))", role: .destructive) {
                    categoryData.removeManualCategories()
                }
                Button(EconomyLocale.isSwedish ? "Avbryt" : "Cancel", role: .cancel) {}
            } message: {
                Text(EconomyLocale.isSwedish
                     ? "Länkade rader från Lön och Lån påverkas inte."
                     : "Linked rows from Salary and Loans are not affected.")
            }
            .sheet(item: $addCategoryInitial) { initial in
                AddCategorySheet(initial: initial) { draft in
                    categoryData.add(removingBlankSubcategories(draft))
                }
            }
            .sheet(isPresented: $showPaywall) { PaywallView() }
            .sheet(isPresented: $showStatementImport) {
                StatementImportView(categoryData: categoryData)
            }
            .sheet(item: $pendingLink) { source in
                NavigationStack {
                    LinkCategoryPicker(source: source, economy: economy, categoryData: categoryData) {
                        pendingLink = nil
                    }
                    .navigationTitle(EconomyLocale.isSwedish ? "Lägg \(source.displayName) i…" : "Add \(source.displayName) to…")
                    #if !os(macOS)
                    .navigationBarTitleDisplayMode(.inline)
                    #endif
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button(EconomyLocale.isSwedish ? "Avbryt" : "Cancel") { pendingLink = nil }
                        }
                    }
                }
            }
            .onAppear {
                #if DEBUG
                // Screenshot hook: `-EkOpenBalance` preselects the Balans
                // chart view (detail matches on case, not on the id).
                if CommandLine.arguments.contains("-EkOpenBalance") {
                    newSelection = .balance(id: categoryData.getBalance().id)
                }
                #endif
            }
            // Detta bestämmer vad som händer vid en selection av en cell
        } detail: {
            switch (newSelection) {
            case .balance:
                BalanceView(category: nil,
                            categories: categoryData.categories.filter { $0.categoryType == .expense },
                            balance: categoryData.getBalance(),
                            onSelectCategory: { newSelection = .category(id: $0.id) })
            case .category(let id):
                if let category = categoryData.categories.first(where: { $0.id == id }) {
                    if let categoryBinding = categoryData.getBindingToCategory(category) {
                        CategoryEditor(category: categoryBinding, onDeleteCategory: {
                            newSelection = nil
                            categoryData.remove(category)
                            // Removing a parental-leave link must
                            // immediately un-pause that person's salary.
                            let restored = applyingParentalLeaveSuppression(categoryData.categories, to: economy.values)
                            if restored != categoryData.categories { categoryData.categories = restored }
                        }, moveTargets: categoryData.categories.filter {
                            $0.id != category.id && $0.categoryType == category.categoryType
                        }, onMoveRow: { row, target in
                            categoryData.moveSubcategory(row, from: category.id, to: target.id)
                        })
                    }
                }
            default:
                Text(EconomyLocale.isSwedish ? "Välj en kategori" : "Choose a category")
            }
        }.navigationSplitViewStyle(.balanced)
    }

    /// Manual (unlinked) categories — the only ones the clear button touches.
    private var manualCategories: [Category] {
        categoryData.categories.filter { $0.source == nil }
    }
    private var manualIncomeCount: Int { manualCategories.filter { $0.categoryType == .income }.count }
    private var manualExpenseCount: Int { manualCategories.filter { $0.categoryType == .expense }.count }

    private var householdSubtitle: String {
        let name = householdStore.household.name.trimmingCharacters(in: .whitespaces)
        return name.isEmpty
            ? (EconomyLocale.isSwedish ? "Hushåll" : "Household") : name
    }

    /// The + menu in the top header: new category, or link a loan / parental
    /// leave amount into a category. Salary has no direct add here: it is
    /// snapshotted decoupled from the Lön tab ("Lägg till inkomst i budget"),
    /// so several household incomes can coexist without following the salary
    /// ruler. The Lön item below jumps to that tab instead.
    private var addMenu: some View {
        Menu {
            Button {
                addCategoryInitial = Category(color: ColorOptions.random().rgbaColor)
            } label: {
                Label(EconomyLocale.isSwedish ? "Ny kategori" : "New category", systemImage: "plus")
            }

            // "Lägg till" comes directly under "Ny kategori", before the
            // long default-categories list — otherwise the linked/import
            // actions are scrolled off and easy to miss.
            Section(EconomyLocale.isSwedish ? "Lägg till" : "Add") {
                // Salary is snapshotted on the Lön tab (needs the tax table
                // and salary ruler), so this jumps there instead of adding
                // a row directly.
                Button {
                    EconomyStore.shared.requestTab(.salary)
                } label: {
                    Label(EconomyLocale.isSwedish ? "Lön" : "Salary", systemImage: "banknote")
                }

                // Linked rows are Pro. Tapping them without Pro opens the paywall.
                Button {
                    if store.isPro { pendingLink = .loan } else { showPaywall = true }
                } label: {
                    Label(EconomyLocale.isSwedish ? "Lånebelopp" : "Loan payment", systemImage: "house.fill")
                }
                .disabled(economy.values.loanPayments.isEmpty)

                Button {
                    if store.isPro { pendingLink = .parentalLeave } else { showPaywall = true }
                } label: {
                    Label(EconomyLocale.isSwedish ? "Föräldrapenning" : "Parental leave", systemImage: "figure.and.child.holdinghands")
                }
                .disabled(economy.values.parentalLeaveByPerson.isEmpty)

                Button {
                    if store.isPro { showStatementImport = true } else { showPaywall = true }
                } label: {
                    Label(EconomyLocale.isSwedish ? "Importera kontoutdrag" : "Import bank statement", systemImage: "square.and.arrow.down")
                }
            }

            // Built-in categories (Boende, Livsmedel, …) with their
            // default icon and colour — only those not already used.
            Section(EconomyLocale.isSwedish ? "Standardkategorier" : "Default categories") {
                ForEach(DefaultCategories.all) { def in
                    if !categoryData.categories.contains(where: { $0.categoryType == def.type && DefaultCategories.titleMatches($0.title, def.title) }) {
                        Button {
                            addCategoryInitial = DefaultCategories.category(for: def)
                        } label: {
                            Label(def.title, systemImage: def.symbol)
                        }
                    }
                }
            }
        } label: {
            // Same plain plus icon as the Loans tab — the toolbar styles it
            // (glass circle) instead of a hand-rolled pill.
            Image(systemName: "plus")
        }
        .accessibilityLabel(EconomyLocale.isSwedish ? "Lägg till" : "Add")
        .accessibilityIdentifier("budget-add-menu")
    }
}
#endif
#if canImport(SwiftUI)
/// Ask which category a linked amount (loan payment, net salary, parental
/// leave) should live in, instead of always creating a new top-level row.
/// Picking an existing category adds the amount as a linked subcategory of
/// it; picking "Ny kategori" creates a standalone linked row as before.
/// Add-category sheet. Owns its own draft, seeded from `initial`, so the
/// toolbar's disabled state always reflects the draft the user sees —
/// including when a default category pre-fills the title.
struct AddCategorySheet: View {
    @Environment(\.dismiss) private var dismiss
    let initial: Category
    let onConfirm: (Category) -> Void
    @State private var draft: Category

    init(initial: Category, onConfirm: @escaping (Category) -> Void) {
        self.initial = initial
        self.onConfirm = onConfirm
        _draft = State(initialValue: initial)
    }

    var body: some View {
        NavigationStack {
            CategoryEditor(category: $draft)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(EconomyLocale.isSwedish ? "Avbryt" : "Cancel") {
                            dismiss()
                        }
                    }
                    ToolbarItem {
                        Button {
                            onConfirm(draft)
                            dismiss()
                        } label: {
                            Text(EconomyLocale.isSwedish ? "Lägg till" : "Add")
                        }
                        .accessibilityIdentifier("budget-add-category-confirm")
                        .disabled(draft.title.isEmpty)
                    }
                }
        }
    }
}

struct LinkCategoryPicker: View {
    let source: BudgetRowSource
    @ObservedObject var economy: EconomyStoreModel
    @ObservedObject var categoryData: CategoryData
    let onDone: () -> Void

    /// First step for `.loan` / `.parentalLeave`: which loan or person.
    @State private var loanID: UUID?
    @State private var personID: UUID?

    private var matchingCategories: [Category] {
        categoryData.categories.filter { $0.categoryType == source.categoryType }
    }

    private var needsLoanChoice: Bool { source == .loan && loanID == nil }
    private var needsPersonChoice: Bool { source == .parentalLeave && personID == nil }

    var body: some View {
        if needsLoanChoice {
            loanChoiceList
        } else if needsPersonChoice {
            personChoiceList
        } else {
            placementList
        }
    }

    private var loanChoiceList: some View {
        List {
            Section {
                ForEach(economy.values.loanPayments) { payment in
                    Button {
                        loanID = payment.id
                    } label: {
                        HStack {
                            Text(payment.title)
                            Spacer()
                            Text("\(kr(payment.monthly)) kr/mån")
                                .foregroundStyle(.secondary)
                        }
                    }
                    .disabled(isLinkedLoan(payment.id, in: categoryData.categories))
                }
            } header: {
                Text(EconomyLocale.isSwedish ? "Välj lån" : "Choose a loan")
            } footer: {
                Text(EconomyLocale.isSwedish
                     ? "Varje lån länkas separat, med sitt eget namn och belopp."
                     : "Each loan is linked separately, with its own name and amount.")
            }
        }
    }

    private var personChoiceList: some View {
        List {
            Section {
                ForEach(economy.values.parentalLeaveByPerson) { benefit in
                    Button {
                        personID = benefit.id
                    } label: {
                        HStack {
                            Text(benefit.name)
                            Spacer()
                            Text("\(kr(Double(benefit.monthly))) kr/mån")
                                .foregroundStyle(.secondary)
                        }
                    }
                    .disabled(isLinkedPerson(benefit.id, in: categoryData.categories))
                }
            } header: {
                Text(EconomyLocale.isSwedish ? "Välj person" : "Choose a person")
            } footer: {
                Text(EconomyLocale.isSwedish
                     ? "Beloppet länkas till den här personen och uppdateras när beräkningen görs om. Personens lön pausas i budgeten så länge länken finns."
                     : "The amount is linked to this person and updates when the calculation is redone. The person's salary is paused in the budget while the link exists.")
            }
        }
    }

    private var placementList: some View {
        List {
            Section {
                Button {
                    categoryData.add(linkedCategory(for: source, values: economy.values, loanID: loanID, memberID: personID))
                    onDone()
                } label: {
                    Label(EconomyLocale.isSwedish ? "Ny kategori" : "New category", systemImage: "plus.circle.fill")
                }
            } footer: {
                Text(EconomyLocale.isSwedish
                     ? "Skapar en egen rad för \(linkedTitle(for: source, values: economy.values, loanID: loanID, memberID: personID)) (\(source.sourceLabel))."
                     : "Creates a separate row for \(linkedTitle(for: source, values: economy.values, loanID: loanID, memberID: personID)) (\(source.sourceLabel)).")
            }
            if !matchingCategories.isEmpty {
                Section(EconomyLocale.isSwedish ? "Befintliga kategorier" : "Existing categories") {
                    ForEach(matchingCategories) { category in
                        Button {
                            if let index = categoryData.categories.firstIndex(where: { $0.id == category.id }) {
                                categoryData.categories[index] = categoryWithLinkedSubcategory(category, source: source, values: economy.values, loanID: loanID, memberID: personID)
                            }
                            onDone()
                        } label: {
                            HStack {
                                Image(systemName: category.symbol)
                                Text(category.title)
                                Spacer()
                                Text(linkedTitle(for: source, values: economy.values, loanID: loanID, memberID: personID))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
    }

    private func kr(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = " "
        formatter.maximumFractionDigits = 0
        return formatter.string(from: NSNumber(value: value)) ?? "0"
    }
}
#endif
