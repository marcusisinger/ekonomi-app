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
    /// Which loan a `.loan` row follows. Missing in older saved data.
    public var sourceLoanID: UUID?
    /// Which household member a `.parentalLeave` row follows. Missing in older saved data.
    public var sourcePersonID: UUID?

    public init(id: UUID = UUID(), name: String, value: Int, source: BudgetRowSource? = nil, sourceLoanID: UUID? = nil, sourcePersonID: UUID? = nil) {
        self.id = id
        self.name = name
        self.value = value
        self.source = source
        self.sourceLoanID = sourceLoanID
        self.sourcePersonID = sourcePersonID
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
    /// Which loan a `.loan` row follows. Missing in older saved data.
    public var sourceLoanID: UUID?
    /// Which household member a `.parentalLeave` row follows. Missing in older saved data.
    public var sourcePersonID: UUID?

    public init(id: UUID = UUID(),
                symbol: String = CategorySymbols.randomName(),
                color: RGBAColor = RGBAColor(r: 1, g: 1, b: 1, a: 1),
                title: String = "",
                subcategories: [Subcategory] = [Subcategory(name: "", value: 0)],
                categoryType: CategoryType = .expense,
                source: BudgetRowSource? = nil,
                sourceLoanID: UUID? = nil,
                sourcePersonID: UUID? = nil) {
        self.id = id
        self.symbol = symbol
        self.color = color
        self.title = title
        self.subcategories = subcategories
        self.categoryType = categoryType
        self.source = source
        self.sourceLoanID = sourceLoanID
        self.sourcePersonID = sourcePersonID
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
/// For `.loan`, `loanID` names the row after that loan and ties it to its
/// individual payment instead of the aggregate.
public func linkedCategory(for source: BudgetRowSource, values: EconomyValues, loanID: UUID? = nil, memberID: UUID? = nil) -> Category {
    let title = linkedTitle(for: source, values: values, loanID: loanID, memberID: memberID)
    let amount = linkedAmount(for: source, loanID: loanID, memberID: memberID, in: values) ?? 0
    return Category(
        title: title,
        subcategories: [Subcategory(name: title, value: amount, source: source, sourceLoanID: loanID, sourcePersonID: memberID)],
        categoryType: source.categoryType,
        source: source,
        sourceLoanID: loanID,
        sourcePersonID: memberID
    )
}

/// Title of the loan with `id`, if the store knows it.
public func loanTitle(for id: UUID?, in values: EconomyValues) -> String? {
    guard let id else { return nil }
    return values.loanPayments.first(where: { $0.id == id })?.title
}

/// Title of the household member with `id`, if the store knows it.
public func personTitle(for id: UUID?, in values: EconomyValues) -> String? {
    guard let id else { return nil }
    return values.parentalLeaveByPerson.first(where: { $0.id == id })?.name
}

/// Row title for a link: the loan's name, "Föräldrapenning — <person>" for a
/// person-linked parental leave, else the generic source name.
public func linkedTitle(for source: BudgetRowSource, values: EconomyValues, loanID: UUID? = nil, memberID: UUID? = nil) -> String {
    if source == .loan, let loan = loanTitle(for: loanID, in: values) { return loan }
    if source == .parentalLeave, let name = personTitle(for: memberID, in: values) {
        return EconomyLocale.isSwedish ? "Föräldrapenning — \(name)" : "Parental leave — \(name)"
    }
    return source.displayName
}

/// Updates every linked row from the store snapshot; manual rows are untouched.
/// A source may be linked as a whole category (`Category.source`) or as a
/// single subcategory inside a manual category (`Subcategory.source`).
public func applyingLinkedValues(_ categories: [Category], to values: EconomyValues) -> [Category] {
    categories.map { category in
        var updated = category
        if let source = updated.source {
            let amount = linkedAmount(for: source, loanID: updated.sourceLoanID, memberID: updated.sourcePersonID, in: values) ?? 0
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
                updated.subcategories[index].value = linkedAmount(for: subSource, loanID: updated.subcategories[index].sourceLoanID, memberID: updated.subcategories[index].sourcePersonID, in: values) ?? 0
                changed = true
            }
        }
        return changed ? updated : category
    }
}

/// Breaks any live salary link: salary is decoupled-only (added from the
/// Lön tab as frozen snapshots, so a household can have several incomes),
/// so an older linked salary row is frozen at its current amount instead
/// of following the salary ruler. Loan and parental-leave links are kept.
public func decouplingSalaryRows(_ categories: [Category]) -> [Category] {
    categories.map { category in
        var updated = category
        if updated.source == .salary {
            updated.source = nil
        }
        for index in updated.subcategories.indices {
            if updated.subcategories[index].source == .salary {
                updated.subcategories[index].source = nil
            }
        }
        return updated
    }
}

/// Whether `source` is already linked somewhere in `categories` (whole
/// category or subcategory). Used to avoid linking the same source twice.
public func isLinked(_ source: BudgetRowSource, in categories: [Category]) -> Bool {
    categories.contains { category in
        category.source == source || category.subcategories.contains { $0.source == source }
    }
}

private func isLoanLink(_ category: Category, loanID: UUID) -> Bool {
    guard category.source == .loan else { return false }
    return category.sourceLoanID == loanID
        || category.subcategories.contains { $0.source == .loan && $0.sourceLoanID == loanID }
}

/// Whether the specific loan `id` is already linked somewhere.
public func isLinkedLoan(_ id: UUID, in categories: [Category]) -> Bool {
    categories.contains { isLoanLink($0, loanID: id) }
}

/// A category with a linked amount added as a subcategory, for the case
/// where the user picks an existing category when linking a source.
public func categoryWithLinkedSubcategory(_ category: Category, source: BudgetRowSource, values: EconomyValues, loanID: UUID? = nil, memberID: UUID? = nil) -> Category {
    var updated = category
    let title = linkedTitle(for: source, values: values, loanID: loanID, memberID: memberID)
    updated.subcategories.append(Subcategory(name: title, value: linkedAmount(for: source, loanID: loanID, memberID: memberID, in: values) ?? 0, source: source, sourceLoanID: loanID, sourcePersonID: memberID))
    return updated
}

private func isPersonLink(_ category: Category, personID: UUID) -> Bool {
    guard category.source == .parentalLeave else { return false }
    return category.sourcePersonID == personID
        || category.subcategories.contains { $0.source == .parentalLeave && $0.sourcePersonID == personID }
}

/// Whether the specific person's parental-leave benefit is already linked.
public func isLinkedPerson(_ id: UUID, in categories: [Category]) -> Bool {
    categories.contains { isPersonLink($0, personID: id) }
}

/// Splits a snapshot title such as "Nettolön — Marcus" into its income
/// type and the person it belongs to. Titles without " — " give a nil person.
private func splitSnapshotTitle(_ title: String) -> (type: String, person: String?) {
    let parts = title.components(separatedBy: " — ")
    guard parts.count == 2 else { return (title, nil) }
    return (parts[0], parts[1])
}

/// Name of a category's first subcategory ("" when it has none) — used to
/// tell snapshot rows apart by (type, person) rather than by title alone.
private func firstSubcategoryName(_ category: Category) -> String {
    category.subcategories.first?.name ?? ""
}

/// A decoupled income row from a Lön-tab snapshot: `source` stays nil, so
/// `applyingLinkedValues` never touches it and the ruler can move freely.
/// Heading shows only the income type ("Nettolön"); the person ("Marcus")
/// goes in the subcategory, which CategoryRow renders as the subheading —
/// the full "Nettolön — Marcus" form appears once, not twice. Numbered
/// when another snapshot row for the same type *and* person already exists
/// ("Nettolön", "Nettolön 2", ...), so a household can add several incomes.
public func snapshotCategory(for snapshot: EconomyValues.HouseholdIncomeSnapshot,
                             existing: [Category]) -> Category {
    let (type, person) = splitSnapshotTitle(snapshot.title)
    let count = existing.filter {
        $0.title == type && firstSubcategoryName($0) == (person ?? "")
    }.count
    let title = count == 0 ? type : "\(type) \(count + 1)"
    return Category(symbol: "banknote.fill",
                    color: RGBAColor(r: 0.2, g: 0.7, b: 0.3, a: 1),
                    title: title,
                    subcategories: [Subcategory(name: person ?? "", value: snapshot.amount)],
                    categoryType: .income,
                    source: nil)
}

/// Rewrites snapshot rows saved before the type/person split: a row whose
/// single subcategory is named exactly like the category title (the old
/// snapshot signature, e.g. title "Nettolön — Marcus" with a subcategory
/// also named "Nettolön — Marcus") becomes heading = type, subcategory =
/// person. Rows already in the new form are left untouched, so this is
/// idempotent and safe to run on every launch.
public func normalizingSnapshotRows(_ categories: [Category]) -> [Category] {
    var counts: [String: Int] = [:]
    return categories.map { category in
        guard category.source == nil,
              category.subcategories.count == 1,
              category.subcategories[0].name == category.title else { return category }
        let (type, person) = splitSnapshotTitle(category.title)
        let key = type + "\u{1}" + (person ?? "")
        let count = counts[key, default: 0]
        counts[key] = count + 1
        var updated = category
        updated.title = count == 0 ? type : "\(type) \(count + 1)"
        updated.subcategories[0].name = person ?? ""
        return updated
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