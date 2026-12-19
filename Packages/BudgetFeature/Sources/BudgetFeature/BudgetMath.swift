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

    public init(id: UUID = UUID(), name: String, value: Int) {
        self.id = id
        self.name = name
        self.value = value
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

    public init(id: UUID = UUID(),
                symbol: String = CategorySymbols.randomName(),
                color: RGBAColor = RGBAColor(r: 1, g: 1, b: 1, a: 1),
                title: String = "",
                subcategories: [Subcategory] = [Subcategory(name: "", value: 0)],
                categoryType: CategoryType = .expense) {
        self.id = id
        self.symbol = symbol
        self.color = color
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