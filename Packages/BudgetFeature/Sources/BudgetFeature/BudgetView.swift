#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

/// Budget module — household budget editor on top of BudgetMath.
public struct BudgetView: View {
    @State private var income = [Subcategory(name: "Lön", value: 28000)]
    @State private var expenses = [Subcategory(name: "Hem", value: 15000),
                                   Subcategory(name: "El", value: 1500)]

    public init() {}

    private var incomeCategory: Category {
        Category(title: "Inkomst", subcategories: income, categoryType: .income)
    }
    private var expenseCategory: Category {
        Category(title: "Utgift", subcategories: expenses, categoryType: .expense)
    }
    private var balance: Balance {
        Balance(income: incomeCategory.sum, expenses: expenseCategory.sum)
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section("Kvar i månaden") {
                    LabeledContent("Balance", value: "\(balance.absolute.formatted()) kr")
                    LabeledContent("Andel av inkomst",
                                   value: String(format: "%.0f %%", balance.fraction * 100))
                }

                editorSection(title: "Inkomst", rows: $income, type: .income)
                editorSection(title: "Utgift", rows: $expenses, type: .expense)
            }
            .navigationTitle("Budget")
        }
    }

    @ViewBuilder
    private func editorSection(title: String, rows: Binding<[Subcategory]>, type: CategoryType) -> some View {
        Section {
            ForEach(rows.wrappedValue.indices, id: \.self) { i in
                HStack {
                    TextField("Post", text: rows[i].name)
                    TextField("kr", value: rows[i].value, format: .number)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 90)
                }
            }
            .onDelete { indices in rows.wrappedValue.remove(atOffsets: indices) }

            Button {
                rows.wrappedValue.append(Subcategory(name: "", value: 0))
            } label: {
                Label("Lägg till", systemImage: "plus")
            }
        } header: {
            HStack {
                Text(title)
                Spacer()
                Text("\(Category(title: title, subcategories: rows.wrappedValue, categoryType: type).sum.formatted()) kr")
                    .foregroundStyle(.secondary)
            }
        }
    }
}

#endif