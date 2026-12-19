import Foundation

// Pure budget models, ported from budget-app. Presentation (symbols, colors) lives in the UI layer.

public enum CategoryType: String, Codable, Sendable {
    case expense
    case income
}

public struct Subcategory: Hashable, Codable, Sendable {
    public var name: String
    public var value: Int

    public init(name: String, value: Int) {
        self.name = name
        self.value = value
    }
}

public struct Category: Hashable, Codable, Sendable {
    public var title: String = ""
    public var subcategories: [Subcategory] = [Subcategory(name: "", value: 0)]
    public var categoryType: CategoryType = .expense

    public init(title: String = "", subcategories: [Subcategory] = [Subcategory(name: "", value: 0)],
                categoryType: CategoryType = .expense) {
        self.title = title
        self.subcategories = subcategories
        self.categoryType = categoryType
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

public struct Balance: Hashable, Codable, Sendable {
    public var income: Int
    public var expenses: Int   // negative by convention

    public init(income: Int, expenses: Int) {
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