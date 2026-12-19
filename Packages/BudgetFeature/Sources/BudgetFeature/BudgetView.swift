#if canImport(SwiftUI)
import SwiftUI

/// What the detail pane shows, mirroring budget-app's Selection enum.
enum Selection: Hashable {
    case category(id: Category.ID)
    case balance(id: Balance.ID)
}

/// Budget module — port of budget-app's CategoryList (Hushållsbudget).
public struct BudgetView: View {
    @StateObject private var categoryData = CategoryData()

    public init() {}

    public var body: some View {
        CategoryListView(categoryData: categoryData)
            .task {
                categoryData.load()
            }
            .onChange(of: categoryData.categories) {
                categoryData.save()
            }
    }
}

struct CategoryList: View {
    @State private var columnVisibility =
    NavigationSplitViewVisibility.all
    @ObservedObject var categoryData: CategoryData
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
                    Button {
                        newCategory = Category(color: ColorOptions.random().rgbaColor)
                        isAddingNewCategory = true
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