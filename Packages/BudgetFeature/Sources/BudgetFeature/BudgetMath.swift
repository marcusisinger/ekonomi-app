import Foundation
import EconomyKit

// Pure budget models, ported from budget-app. Presentation (symbols, colors) lives in the UI layer.

public enum CategoryType: String, CaseIterable, Codable, Identifiable, Sendable {
    case income = "Inkomst"
    case expense = "Utgift"

    public var id: String { rawValue }
    /// Display name as shown in the original app ("Inkomst" / "Utgift").
    public var name: String { rawValue }
}

/// Stored color of a category (ported from budget-app's RGBAColor).
public struct RGBAColor: Codable, Hashable, Sendable {
    public var r: CGFloat
    public var g: CGFloat
    public var b: CGFloat
    public var a: CGFloat

    public init(r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat) {
        self.r = r
        self.g = g
        self.b = b
        self.a = a
    }
}

public struct Subcategory: Hashable, Codable, Sendable, Identifiable {
    public var id = UUID()
    public var name: String
    public var value: Int
    /// Set when this row is driven by the shared economy store (auto-updated).
    /// Missing in older saved data, which decodes as nil.
    public var source: BudgetRowSource?

    public init(id: UUID = UUID(), name: String, value: Int, source: BudgetRowSource? = nil) {
        self.id = id
        self.name = name
        self.value = value
        self.source = source
    }
}

public struct Category: Hashable, Codable, Sendable, Identifiable {
    public var id = UUID()
    /// SF Symbol name; random from the shared symbol list when not given.
    public var symbol: String
    public var color: RGBAColor
    public var title: String = ""
    public var subcategories: [Subcategory] = [Subcategory(name: "", value: 0)]
    public var categoryType: CategoryType = .expense
    /// Set when the row is driven by the shared economy store (auto-updated).
    /// Missing in older saved data, which decodes as nil.
    public var source: BudgetRowSource?

    public init(id: UUID = UUID(),
                symbol: String = CategorySymbols.randomName(),
                color: RGBAColor = RGBAColor(r: 1, g: 1, b: 1, a: 1),
                title: String = "",
                subcategories: [Subcategory] = [Subcategory(name: "", value: 0)],
                categoryType: CategoryType = .expense,
                source: BudgetRowSource? = nil) {
        self.id = id
        self.symbol = symbol
        self.color = color
        self.title = title
        self.subcategories = subcategories
        self.categoryType = categoryType
        self.source = source
    }

    /// Expenses sum to a negative number, income to a positive one.
    public var sum: Int {
        switch categoryType {
        case .expense:
            return subcategories.reduce(0) { $0 - $1.value }
        case .income:
            return subcategories.reduce(0) { $0 + $1.value }
        }
    }
}

// MARK: - Linked rows (integration with the shared economy store)

/// So `BudgetRowSource` can drive `.sheet(item:)`. Local to this module.
extension BudgetRowSource: Identifiable {
    public var id: String { rawValue }
}

extension BudgetRowSource {
    /// Row title shown in the budget and in the "Lägg till" menu.
    public var displayName: String {
        switch self {
        case .salary: return "Nettolön"
        case .loan: return "Lånebelopp"
        case .parentalLeave: return "Föräldrapenning"
        }
    }

    /// Subtitle naming where the amount comes from.
    public var sourceLabel: String {
        switch self {
        case .salary: return "från Lön"
        case .loan: return "från Lån"
        case .parentalLeave: return "från F-kassan"
        }
    }

    public var categoryType: CategoryType {
        switch self {
        case .salary, .parentalLeave: return .income
        case .loan: return .expense
        }
    }
}

/// A fresh linked row carrying the store's current amount (0 when unpublished).
public func linkedCategory(for source: BudgetRowSource, values: EconomyValues) -> Category {
    let amount = linkedAmount(for: source, in: values) ?? 0
    return Category(
        title: source.displayName,
        subcategories: [Subcategory(name: source.displayName, value: amount)],
        categoryType: source.categoryType,
        source: source
    )
}

/// Updates every linked row from the store snapshot; manual rows are untouched.
/// A source may be linked as a whole category (`Category.source`) or as a
/// single subcategory inside a manual category (`Subcategory.source`).
public func applyingLinkedValues(_ categories: [Category], to values: EconomyValues) -> [Category] {
    categories.map { category in
        var updated = category
        if let source = updated.source {
            let amount = linkedAmount(for: source, in: values) ?? 0
            if updated.subcategories.isEmpty {
                updated.subcategories = [Subcategory(name: category.title, value: amount)]
            } else {
                updated.subcategories[0].value = amount
                if updated.subcategories.count > 1 {
                    updated.subcategories = [updated.subcategories[0]]
                }
            }
            return updated
        }
        var changed = false
        for index in updated.subcategories.indices {
            if let subSource = updated.subcategories[index].source {
                updated.subcategories[index].value = linkedAmount(for: subSource, in: values) ?? 0
                changed = true
            }
        }
        return changed ? updated : category
    }
}

/// Whether `source` is already linked somewhere in `categories` (whole
/// category or subcategory). Used to avoid linking the same source twice.
public func isLinked(_ source: BudgetRowSource, in categories: [Category]) -> Bool {
    categories.contains { category in
        category.source == source || category.subcategories.contains { $0.source == source }
    }
}

/// A category with a linked amount added as a subcategory, for the case
/// where the user picks an existing category when linking a source.
public func categoryWithLinkedSubcategory(_ category: Category, source: BudgetRowSource, values: EconomyValues) -> Category {
    var updated = category
    updated.subcategories.append(Subcategory(name: source.displayName, value: linkedAmount(for: source, in: values) ?? 0, source: source))
    return updated
}

/// A decoupled income row from a Lön-tab snapshot: `source` stays nil, so
/// `applyingLinkedValues` never touches it and the ruler can move freely.
/// Numbered when another snapshot row with the same base title already exists
/// ("Nettolön", "Nettolön 2", ...), so a household can add several incomes.
public func snapshotCategory(for snapshot: EconomyValues.HouseholdIncomeSnapshot,
                             existing: [Category]) -> Category {
    let base = snapshot.title
    let count = existing.filter { $0.title == base || $0.title.hasPrefix(base + " ") }.count
    let title = count == 0 ? base : "\(base) \(count + 1)"
    return Category(symbol: "banknote.fill",
                    color: RGBAColor(r: 0.2, g: 0.7, b: 0.3, a: 1),
                    title: title,
                    subcategories: [Subcategory(name: title, value: snapshot.amount)],
                    categoryType: .income,
                    source: nil)
}

public struct Balance: Hashable, Codable, Sendable, Identifiable {
    public var id = UUID()
    public let income: Int
    public let expenses: Int   // negative by convention

    public init(id: UUID = UUID(), income: Int, expenses: Int) {
        self.id = id
        self.income = income
        self.expenses = expenses
    }

    public var absolute: Int { income + expenses }

    /// Share of income left after expenses (1.0 = nothing spent).
    public var fraction: Double {
        guard income != 0 else { return 0 }
        return Double(absolute) / Double(income)
    }
}