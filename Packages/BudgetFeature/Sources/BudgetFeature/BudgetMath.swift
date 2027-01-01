import Foundation
import EconomyKit

// Pure budget models, ported from budget-app. Presentation (symbols, colors) lives in the UI layer.

public enum CategoryType: String, CaseIterable, Codable, Identifiable, Sendable {
    case income = "Inkomst"
    case expense = "Utgift"
    case savings = "Sparande"

    public var id: String { rawValue }
    /// Display name as shown in the original app ("Inkomst" / "Utgift").
    public var name: String { rawValue }
    /// Locale-aware display name for UI ("Income" / "Expense" in English).
    public var displayName: String {
        switch self {
        case .income: return EconomyLocale.isSwedish ? "Inkomst" : "Income"
        case .expense: return EconomyLocale.isSwedish ? "Utgift" : "Expense"
        case .savings: return EconomyLocale.isSwedish ? "Sparande" : "Savings"
        }
    }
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

/// Colors for a single-category breakdown. Golden-ratio hue spacing keeps
/// adjacent rows distinguishable, while the used-color check prevents
/// collisions even when there are more rows than the old fixed palette.
/// This is pure Swift so the color contract can be tested without SwiftUI.
public enum BreakdownColorPalette {
    private static let goldenRatioConjugate = 0.6180339887498949

    public static func colors(count: Int) -> [RGBAColor] {
        guard count > 0 else { return [] }
        var result: [RGBAColor] = []
        result.reserveCapacity(count)
        var used = Set<RGBAColor>()

        for index in 0..<count {
            var hue = (Double(index) * goldenRatioConjugate)
                .truncatingRemainder(dividingBy: 1)
            var color = hsl(hue: hue)
            var attempt = 0
            while used.contains(color) {
                attempt += 1
                hue = (hue + 0.01 * Double(attempt))
                    .truncatingRemainder(dividingBy: 1)
                color = hsl(hue: hue)
            }
            used.insert(color)
            result.append(color)
        }
        return result
    }

    private static func hsl(hue: Double) -> RGBAColor {
        let saturation = 0.65
        let lightness = 0.55
        let chroma = (1 - abs(2 * lightness - 1)) * saturation
        let sectorPosition = hue * 6
        let x = chroma * (1 - abs(sectorPosition.truncatingRemainder(dividingBy: 2) - 1))
        let m = lightness - chroma / 2
        let rgb: (Double, Double, Double)

        switch Int(sectorPosition) % 6 {
        case 0: rgb = (chroma, x, 0)
        case 1: rgb = (x, chroma, 0)
        case 2: rgb = (0, chroma, x)
        case 3: rgb = (0, x, chroma)
        case 4: rgb = (x, 0, chroma)
        default: rgb = (chroma, 0, x)
        }
        return RGBAColor(
            r: CGFloat(rgb.0 + m),
            g: CGFloat(rgb.1 + m),
            b: CGFloat(rgb.2 + m),
            a: 1
        )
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
    /// For a `.loan` row: interest or principal. Missing in older saved data.
    public var part: BudgetRowPart?
    /// True while this person's salary row is paused because a parental-leave
    /// link exists for them: the stored amount is kept but excluded from the
    /// category sum until the link is removed. Missing in older saved data.
    public var onParentalLeave: Bool = false
    /// Manually paused by the user (any row, any category): the amount is
    /// kept stored but excluded from sums and the chart until resumed.
    /// Missing in older saved data, which decodes as false.
    public var paused: Bool = false

    /// Effective pause: automatic (parental leave) or manual.
    public var isPaused: Bool { onParentalLeave || paused }

    public init(id: UUID = UUID(), name: String, value: Int, source: BudgetRowSource? = nil, sourceLoanID: UUID? = nil, sourcePersonID: UUID? = nil, part: BudgetRowPart? = nil, onParentalLeave: Bool = false, paused: Bool = false) {
        self.id = id
        self.name = name
        self.value = value
        self.source = source
        self.sourceLoanID = sourceLoanID
        self.sourcePersonID = sourcePersonID
        self.part = part
        self.onParentalLeave = onParentalLeave
        self.paused = paused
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
                color: RGBAColor = RGBAColor(r: 0, g: 0, b: 0, a: 1),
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
    /// Paused rows (`onParentalLeave` or manual `paused`) are excluded —
    /// the amount stays stored but does not count.
    public var sum: Int {
        let counted = subcategories.filter { !$0.isPaused }
        switch categoryType {
        case .expense:
            return counted.reduce(0) { $0 - $1.value }
        case .income, .savings:
            // Savings are positive like income: money set aside, not spent.
            return counted.reduce(0) { $0 + $1.value }
        }
    }
}

// MARK: - Linked rows (integration with the shared economy store)

extension BudgetRowSource {
    /// Row title shown in the budget and in the "Lägg till" menu.
    public var displayName: String {
        switch self {
        case .salary: return EconomyLocale.isSwedish ? "Lön" : "Salary"
        case .loan: return EconomyLocale.isSwedish ? "Lånebelopp" : "Loan payment"
        case .parentalLeave: return EconomyLocale.isSwedish ? "Föräldrapenning" : "Parental leave"
        }
    }

    /// Subtitle naming where the amount comes from.
    public var sourceLabel: String {
        switch self {
        case .salary: return EconomyLocale.isSwedish ? "från Lön" : "from Salary"
        case .loan: return EconomyLocale.isSwedish ? "från Lån" : "from Loans"
        case .parentalLeave: return EconomyLocale.isSwedish ? "från föräldrapenning" : "from Parental Leave"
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
    // Linked categories need a visible colour from the start — the
    // Category default (black) and any legacy white colour are
    // invisible in the donut and list in one of the two appearances.
    let color: RGBAColor
    switch source {
    case .loan: color = RGBAColor(r: 0.69, g: 0.32, b: 0.87, a: 1)        // purple
    case .parentalLeave: color = RGBAColor(r: 0.0, g: 0.78, b: 0.75, a: 1) // teal
    case .salary: color = RGBAColor(r: 0.20, g: 0.78, b: 0.35, a: 1)      // green
    }
    if source == .loan, loanID != nil {
        // A per-loan link is split into interest and principal rows.
        // Without a loanID the aggregate fallback stays a single row.
        return Category(
            color: color,
            title: title,
            subcategories: loanSplitSubcategories(title: title, loanID: loanID, in: values),
            categoryType: source.categoryType,
            source: source,
            sourceLoanID: loanID,
            sourcePersonID: memberID
        )
    }
    let amount = linkedAmount(for: source, loanID: loanID, memberID: memberID, in: values) ?? 0
    return Category(
        color: color,
        title: title,
        subcategories: [Subcategory(name: title, value: amount, source: source, sourceLoanID: loanID, sourcePersonID: memberID)],
        categoryType: source.categoryType,
        source: source,
        sourceLoanID: loanID,
        sourcePersonID: memberID
    )
}

/// The two subcategories of a loan link: Ränta and Amortering, each tied
/// to its part of the loan's first-year payment.
func loanSplitSubcategories(title: String, loanID: UUID?, in values: EconomyValues) -> [Subcategory] {
    let interestName = EconomyLocale.isSwedish ? "Ränta" : "Interest"
    let mortgageName = EconomyLocale.isSwedish ? "Amortering" : "Mortgage"
    return [
        Subcategory(name: interestName,
                    value: linkedAmount(for: .loan, loanID: loanID, memberID: nil, part: .interest, in: values) ?? 0,
                    source: .loan, sourceLoanID: loanID, part: .interest),
        Subcategory(name: mortgageName,
                    value: linkedAmount(for: .loan, loanID: loanID, memberID: nil, part: .mortgage, in: values) ?? 0,
                    source: .loan, sourceLoanID: loanID, part: .mortgage)
    ]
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
            if source == .loan, updated.sourceLoanID != nil {
                // Loan links update per part; a legacy single-row link is
                // split into Ränta + Amortering on first sync.
                if updated.subcategories.count == 1, updated.subcategories[0].part == nil {
                    updated.subcategories = loanSplitSubcategories(title: category.title, loanID: updated.sourceLoanID, in: values)
                } else if !updated.subcategories.isEmpty {
                    for index in updated.subcategories.indices {
                        if let part = updated.subcategories[index].part {
                            updated.subcategories[index].value = linkedAmount(for: .loan, loanID: updated.sourceLoanID, memberID: nil, part: part, in: values) ?? 0
                        }
                    }
                }
                return updated
            }
            let amount = linkedAmount(for: source, loanID: updated.sourceLoanID, memberID: updated.sourcePersonID, in: values) ?? 0
            if updated.subcategories.isEmpty {
                updated.subcategories = [Subcategory(name: category.title, value: amount)]
            } else {
                // Update one linked row and preserve manual or extra rows.
                // Older whole-category links may not mark their subcategory,
                // so fall back to the first row when no source is present.
                let linkedIndex = updated.subcategories.firstIndex { $0.source != nil } ?? 0
                updated.subcategories[linkedIndex].value = amount
            }
            return updated
        }
        var changed = false
        for index in updated.subcategories.indices {
            if let subSource = updated.subcategories[index].source {
                // Pass `part` so a loan split into Ränta + Amortering inside a
                // manual category refreshes each row from its own share
                // instead of both mirroring the total monthly payment.
                updated.subcategories[index].value = linkedAmount(for: subSource, loanID: updated.subcategories[index].sourceLoanID, memberID: updated.subcategories[index].sourcePersonID, part: updated.subcategories[index].part, in: values) ?? 0
                changed = true
            }
        }
        return changed ? updated : category
    }
}

/// Freezes Pro-linked rows when Pro is no longer active. The rows, values,
/// symbols and identifying metadata stay in place, but `source` is removed
/// so `applyingLinkedValues` no longer updates them. Parental-leave pause
/// flags are cleared because their link no longer exists; manual pauses stay.
public func unlinkingProRows(_ categories: [Category]) -> [Category] {
    categories.map { category in
        var updated = category
        updated.source = nil
        updated.subcategories = updated.subcategories.map { subcategory in
            var copy = subcategory
            copy.source = nil
            copy.onParentalLeave = false
            return copy
        }
        return updated
    }
}

/// Pauses a person's salary row while a parental-leave link exists for
/// them — the toggle behind "add parental leave to budget": linking the
/// benefit switches that person's salary off (kept stored, excluded from
/// sums), and removing the link switches it back on. A person counts as
/// on leave only when a `.parentalLeave` row for their member id exists
/// in `categories`; salary rows are manual (unlinked). New snapshots use
/// stable member IDs; old rows without IDs retain a name-based fallback.
public func applyingParentalLeaveSuppression(_ categories: [Category], to values: EconomyValues) -> [Category] {
    let linkedPersonIDs = Set(categories.flatMap { category -> [UUID] in
        var ids: [UUID] = []
        if category.source == .parentalLeave, let personID = category.sourcePersonID { ids.append(personID) }
        ids += category.subcategories.compactMap {
            ($0.source == .parentalLeave) ? $0.sourcePersonID : nil
        }
        return ids
    })
    // Pause by member ID, with names only as a legacy fallback from the
    // published store and leave row titles ("Föräldrapenning — Eléni").
    // A freshly added link pauses salary immediately even before store republish.
    let linkedBenefits = values.parentalLeaveByPerson
        .filter { linkedPersonIDs.contains($0.id) }
    let leavePersonIDs = linkedBenefits.map(\.id)
    var leaveNames: [String] = linkedBenefits.map { $0.name }
    for category in categories {
        if category.source == .parentalLeave, let suffix = personSuffix(of: category.title) {
            leaveNames.append(suffix)
        }
        for sub in category.subcategories where sub.source == .parentalLeave {
            if let suffix = personSuffix(of: sub.name) { leaveNames.append(suffix) }
        }
    }
    guard !leavePersonIDs.isEmpty || !leaveNames.isEmpty else {
        // No leave links: clear any stale flags from a removed link.
        return categories.map { category in
            guard category.subcategories.contains(where: \.onParentalLeave) else { return category }
            var updated = category
            updated.subcategories = updated.subcategories.map { sub in
                var copy = sub; copy.onParentalLeave = false; return copy
            }
            return updated
        }
    }
    return categories.map { category in
        guard category.categoryType == .income, category.source == nil else { return category }
        var updated = category
        var changed = false
        for index in updated.subcategories.indices {
            guard updated.subcategories[index].source == nil,
                  !updated.subcategories[index].name.isEmpty else { continue }
            let subcategory = updated.subcategories[index]
            let paused: Bool
            if let personID = subcategory.sourcePersonID {
                paused = leavePersonIDs.contains(personID)
            } else {
                paused = leaveNames.contains {
                    $0.caseInsensitiveCompare(subcategory.name) == .orderedSame
                }
            }
            if updated.subcategories[index].onParentalLeave != paused {
                updated.subcategories[index].onParentalLeave = paused
                changed = true
            }
        }
        return changed ? updated : category
    }
}

/// Build the single budget snapshot used by every tab. The pipeline is
/// intentionally shared so Home, Budget, and Loans cannot publish different
/// linked amounts or parental-leave suppressions.
public func budgetSnapshotRows(_ categories: [Category], values: EconomyValues) -> [Category] {
    let normalized = normalizingSnapshotRows(decouplingSalaryRows(categories))
    let linked = applyingLinkedValues(normalized, to: values)
    return applyingParentalLeaveSuppression(linked, to: values)
}

/// The person part of a linked leave title ("Föräldrapenning — Eléni").
private func personSuffix(of title: String) -> String? {
    let parts = title.components(separatedBy: " \u{2014} ")
    guard parts.count == 2 else { return nil }
    return parts[1]
}

/// A copy of a row for the editor's Duplicate action: new identity, same
/// data, marked as a copy in the name.
public func duplicating(_ sub: Subcategory) -> Subcategory {
    var copy = sub
    copy.id = UUID()
    copy.name += EconomyLocale.isSwedish ? " (kopia)" : " (copy)"
    return copy
}

/// Drops blank placeholder rows (no name, 0 kr, unlinked) left behind when
/// adding a row and backing out. Keeps at least one row so the editor
/// always has something to edit.
public func removingBlankSubcategories(_ category: Category) -> Category {
    var updated = category
    let kept = updated.subcategories.filter {
        !$0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || $0.value != 0 || $0.source != nil
    }
    updated.subcategories = kept.isEmpty ? [Subcategory(name: "", value: 0)] : kept
    return updated
}

/// Prepares a category after statement import. Real rows are ordered largest
/// amount first, with names breaking ties. Blank zero placeholders are kept
/// at the bottom so they do not look like imported transactions and manual
/// blank rows are not lost.
public func preparingImportedCategory(_ category: Category) -> Category {
    func isPlaceholder(_ row: Subcategory) -> Bool {
        row.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && row.value == 0 && row.source == nil
    }

    let placeholders = category.subcategories.filter(isPlaceholder)
    let rows = category.subcategories.filter { !isPlaceholder($0) }.sorted {
        let left = abs($0.value)
        let right = abs($1.value)
        if left != right { return left > right }
        return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
    }
    var updated = category
    updated.subcategories = rows + placeholders
    return updated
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
    if source == .loan, loanID != nil {
        // A loan linked into an existing category still splits into
        // Ränta + Amortering rows.
        let title = linkedTitle(for: source, values: values, loanID: loanID, memberID: memberID)
        updated.subcategories.append(contentsOf: loanSplitSubcategories(title: title, loanID: loanID, in: values))
        return updated
    }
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

/// Snapshot headings used before the rename to "Lön"/"Salary". An
/// existing row under an old heading is matched and renamed instead of
/// spawning a second salary category.
private func isLegacySalaryTitle(_ title: String) -> Bool {
    title == "Nettolön" || title == "Net salary"
}

/// All salary heading spellings: current ("Lön"/"Salary") plus legacy.
private func isSalaryHeading(_ title: String) -> Bool {
    title == "Lön" || title == "Salary" || isLegacySalaryTitle(title)
}

/// Merges a decoupled income snapshot into `categories`: one category per
/// income type ("Lön"), one subcategory per person. Re-adding the
/// same person's income updates that person's row instead of creating a
/// duplicate category. `source` stays nil, so `applyingLinkedValues` never
/// touches the row and the salary ruler can move freely. The heading shows
/// only the income type; the person ("Marcus") goes in the subcategory,
/// which CategoryRow renders as the subheading.
public func mergingSnapshot(_ snapshot: EconomyValues.HouseholdIncomeSnapshot,
                            into categories: [Category]) -> [Category] {
    let (type, person) = splitSnapshotTitle(snapshot.title)
    guard let index = categories.firstIndex(where: {
        $0.source == nil && $0.categoryType == .income
            && ($0.title == type || (isSalaryHeading(type) && isSalaryHeading($0.title)))
    }) else {
        return categories + [Category(symbol: "banknote.fill",
                                      color: RGBAColor(r: 0.2, g: 0.7, b: 0.3, a: 1),
                                      title: type,
                                      subcategories: [Subcategory(name: person ?? "", value: snapshot.amount,
                                                                   sourcePersonID: snapshot.memberID)],
                                      categoryType: .income,
                                      source: nil)]
    }
    var updated = categories
    var category = updated[index]
    if isLegacySalaryTitle(category.title) && !isLegacySalaryTitle(type) {
        // Renaming a legacy "Nettolön" heading to the current "Lön".
        category.title = type
    }
    if let subIndex = category.subcategories.firstIndex(where: { subcategory in
        if let personID = subcategory.sourcePersonID {
            return personID == snapshot.memberID
        }
        // Legacy rows have no stable identity. Match only an unlinked row
        // with the same person name, then attach the snapshot's member ID.
        return subcategory.source == nil && subcategory.name == (person ?? "")
    }) {
        category.subcategories[subIndex].value = snapshot.amount
        category.subcategories[subIndex].sourcePersonID = snapshot.memberID
        if let person { category.subcategories[subIndex].name = person }
    } else {
        category.subcategories.append(Subcategory(name: person ?? "", value: snapshot.amount,
                                                   sourcePersonID: snapshot.memberID))
    }
    updated[index] = category
    return updated
}

/// Stable member IDs with a decoupled income row in `categories`. Income
/// categories with a live `source` are excluded. Deduped, in first-seen order;
/// legacy rows without an ID cannot reliably identify a member and are skipped.
public func incomePersonIDs(in categories: [Category]) -> [UUID] {
    var ids: [UUID] = []
    for category in categories where category.categoryType == .income && category.source == nil {
        for subcategory in category.subcategories {
            if subcategory.source == nil, let personID = subcategory.sourcePersonID,
               !ids.contains(personID) {
                ids.append(personID)
            }
        }
    }
    return ids
}

/// Rewrites snapshot rows saved before the type/person split: a row whose
/// single subcategory is named exactly like the category title (the old
/// snapshot signature, e.g. title "Nettolön — Marcus" with a subcategory
/// also named "Nettolön — Marcus") becomes heading = type, subcategory =
/// person — and several such rows for the same type are merged into one
/// category with one subcategory per person. Rows already in the new form
/// are left untouched, so this is idempotent and safe to run on every launch.
public func normalizingSnapshotRows(_ categories: [Category]) -> [Category] {
    var result: [Category] = []
    var mergedByType: [String: Int] = [:] // type -> index in result
    for category in categories {
        guard category.source == nil,
              category.subcategories.count == 1,
              category.subcategories[0].name == category.title else {
            result.append(category)
            continue
        }
        let (type, person) = splitSnapshotTitle(category.title)
        if let index = mergedByType[type] {
            var existing = result[index]
            if let subIndex = existing.subcategories.firstIndex(where: { $0.name == (person ?? "") }) {
                existing.subcategories[subIndex].value = category.subcategories[0].value
            } else {
                existing.subcategories.append(Subcategory(name: person ?? "", value: category.subcategories[0].value))
            }
            result[index] = existing
        } else {
            var updated = category
            updated.title = type
            updated.subcategories[0].name = person ?? ""
            mergedByType[type] = result.count
            result.append(updated)
        }
    }
    return result
}

/// Calendar day and days-in-month values for the current month card's label.
public struct MonthProgress: Equatable, Sendable {
    public let day: Int
    public let daysInMonth: Int
}

public func monthProgress(for date: Date = Date(), calendar: Calendar = .current) -> MonthProgress {
    let day = calendar.component(.day, from: date)
    let days = calendar.range(of: .day, in: .month, for: date)?.count ?? 30
    return MonthProgress(day: day, daysInMonth: days)
}

public struct Balance: Hashable, Codable, Sendable, Identifiable {
    public var id = UUID()
    public let income: Int
    public let expenses: Int   // negative by convention
    /// Monthly savings total (positive). Deliberately NOT part of
    /// `absolute`: moving money to savings is a transfer, not spending,
    /// so `absolute` is the pre-savings surplus. `afterSavings` is the
    /// disposable headline used by the Budget overview.
    public let savings: Int

    public init(id: UUID = UUID(), income: Int, expenses: Int, savings: Int = 0) {
        self.id = id
        self.income = income
        self.expenses = expenses
        self.savings = savings
    }

    /// Leftover after also setting aside savings — the disposable amount
    /// highlighted by the Budget overview.
    public var afterSavings: Int { absolute - savings }

    public var absolute: Int { income + expenses }

    /// Share of income left after expenses (1.0 = nothing spent).
    public var fraction: Double {
        guard income != 0 else { return 0 }
        return Double(absolute) / Double(income)
    }
}