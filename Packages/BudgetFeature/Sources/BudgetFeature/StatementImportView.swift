#if canImport(SwiftUI)
import SwiftUI
import UniformTypeIdentifiers
import EconomyKit

/// Pro paywall feature: import a bank statement CSV (Nordea-style or a
/// generic date/payee/amount export), review the detected recurring
/// payees, and add the selected ones as budget rows. Single-month
/// statements are grouped by payee and flagged as unproven recurrences.
struct StatementImportView: View {
    @ObservedObject var categoryData: CategoryData
    @Environment(\.dismiss) private var dismiss

    @State private var showingPicker = false
    @State private var suggestions: [StatementImport.Suggestion] = []
    @State private var selected: Set<String> = []
    @State private var searchText = ""
    /// Within a confidence section: largest first, or most frequent
    /// first. Certainty itself stays the section order.
    @State private var sortByAmount = true
    /// payeeKey -> existing category id, or nil for "new category".
    @State private var categoryChoice: [String: UUID?] = [:]
    @State private var errorMessage: String?
    @State private var parseSummary: String?
    @State private var didApply = false

    private var sv: Bool { EconomyLocale.isSwedish }

    var body: some View {
        NavigationStack {
            Group {
                if suggestions.isEmpty {
                    ContentUnavailableView(
                        sv ? "Importera kontoutdrag" : "Import bank statement",
                        systemImage: "doc.text.magnifyingglass",
                        description: Text(sv
                            ? "Välj en CSV-fil från din bank. Vanliga återkommande poster föreslås automatiskt."
                            : "Choose a CSV file from your bank. Common recurring payees are suggested automatically.")
                    )
                    .padding()
                } else {
                    List {
                        if let parseSummary {
                            Text(parseSummary)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Picker(sv ? "Sortera" : "Sort", selection: $sortByAmount) {
                            Text(sv ? "Belopp" : "Amount").tag(true)
                            Text(sv ? "Frekvens" : "Frequency").tag(false)
                        }
                        .pickerStyle(.segmented)
                        .listRowBackground(Color.clear)
                        ForEach(confidenceSections) { section in
                            Section {
                                ForEach(section.items) { suggestion in
                                    SuggestionRow(
                                        suggestion: suggestion,
                                        isSelected: selected.contains(suggestion.id),
                                        categoryChoice: Binding(
                                            get: { categoryChoice[suggestion.id] ?? nil },
                                            set: { categoryChoice[suggestion.id] = $0 }
                                        ),
                                        categories: categoryData.categories.filter {
                                            $0.categoryType == (suggestion.isIncome ? .income : .expense)
                                        }
                                    ) { isOn in
                                        if isOn { selected.insert(suggestion.id) } else { selected.remove(suggestion.id) }
                                    }
                                }
                            } header: {
                                SectionHeader(title: section.title,
                                              count: section.items.count,
                                              selectedCount: section.items.filter { selected.contains($0.id) }.count,
                                              onSelectAll: { section.items.forEach { selected.insert($0.id) } },
                                              onSelectNone: { section.items.forEach { selected.remove($0.id) } })
                                    .textCase(nil)
                            }
                        }
                    }
                    .searchable(text: $searchText,
                                prompt: sv ? "Sök mottagare" : "Search payee")
                }
            }
            .navigationTitle(sv ? "Importera" : "Import")
            #if !os(macOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(sv ? "Avbryt" : "Cancel") { dismiss() }
                }
                ToolbarItem {
                    Button(sv ? "Välj fil" : "Choose file") { showingPicker = true }
                }
                if !suggestions.isEmpty {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(sv ? "Lägg till (\(selected.count))" : "Add (\(selected.count))") { apply() }
                            .disabled(selected.isEmpty)
                    }
                }
            }
            .fileImporter(isPresented: $showingPicker,
                          allowedContentTypes: [.commaSeparatedText, .plainText],
                          allowsMultipleSelection: false) { result in
                handlePick(result)
            }
            .alert(sv ? "Kunde inte läsa filen" : "Could not read the file",
                   isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button(sv ? "OK" : "OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    /// Suggestions grouped by confidence (the certainty order).
    /// Within a group, largest amount first or most frequent first,
    /// per `sortByAmount`. Empty groups are dropped; the search
    /// field filters within the groups instead of replacing them.
    private struct ConfidenceSection: Identifiable {
        let id: StatementImport.Suggestion.Confidence
        let title: String
        let items: [StatementImport.Suggestion]
    }

    private var confidenceSections: [ConfidenceSection] {
        let needle = searchText.trimmingCharacters(in: .whitespaces).lowercased()
        let filtered = suggestions.filter { suggestion in
            guard !needle.isEmpty else { return true }
            return suggestion.payee.lowercased().contains(needle)
                || (suggestion.bankCategory?.lowercased().contains(needle) ?? false)
        }
        func ranked(_ confidence: StatementImport.Suggestion.Confidence, _ title: String) -> ConfidenceSection? {
            let items = filtered.filter { $0.confidence == confidence }
                .sorted {
                    if sortByAmount {
                        if abs($0.amount) != abs($1.amount) { return abs($0.amount) > abs($1.amount) }
                        return $0.occurrences > $1.occurrences
                    }
                    if $0.occurrences != $1.occurrences { return $0.occurrences > $1.occurrences }
                    return abs($0.amount) > abs($1.amount)
                }
            return items.isEmpty ? nil : ConfidenceSection(id: confidence, title: title, items: items)
        }
        return [
            ranked(.high, sv ? "Troligen återkommande" : "Likely recurring"),
            ranked(.medium, sv ? "Möjligen återkommande" : "Possibly recurring"),
            ranked(.low, sv ? "Osäker — bara 2 gånger" : "Uncertain — only twice"),
        ].compactMap { $0 }
    }

    private func handlePick(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result, let url = urls.first else {
            errorMessage = sv ? "Filen kunde inte väljas." : "The file could not be selected."
            return
        }
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            let report = try StatementImport.parseWithReport(data)
            guard !report.transactions.isEmpty else {
                errorMessage = sv ? "Filen innehåller inga rader som kunde tolkas." : "The file contained no rows that could be read."
                return
            }
            parseSummary = report.dataRows > 0
                ? (sv ? "Hittade \(report.transactions.count) av \(report.dataRows) rader\(report.skippedRows > 0 ? " (\(report.skippedRows) hoppades över)" : "")"
                       : "Read \(report.transactions.count) of \(report.dataRows) rows\(report.skippedRows > 0 ? " (\(report.skippedRows) skipped)" : "")")
                : nil
            let found = StatementImport.detectRecurring(in: report.transactions)
            guard !found.isEmpty else {
                errorMessage = sv ? "Inga återkommande poster hittades i filen." : "No recurring payees were found in the file."
                return
            }
            suggestions = found
            // Only the likely ones start checked — the rest are a
            // review list, not a decision already made.
            selected = Set(suggestions.filter { $0.confidence == .high }.map(\.id))
            // Pre-select the target category: an existing one whose
            // title matches the bank category / payee, else the
            // matching default (or the generic one, so an unknown
            // payee still collapses into a shared category).
            // reduce, not Dictionary(uniqueKeysWithValues:) — a
            // duplicate id must never crash the import.
            categoryChoice = suggestions.reduce(into: [String: UUID?]()) { dict, suggestion in
                dict[suggestion.id] = StatementImportView.initialChoice(for: suggestion, in: categoryData.categories)
            }
            errorMessage = nil
        } catch {
            errorMessage = sv ? "Filen verkar inte vara ett kontoutdrag i CSV-format." : "The file does not look like a CSV bank statement."
        }
    }

    /// Initial picker choice for a suggestion: existing category by
    /// folded title match, else a default sentinel, else nil (new).
    static func initialChoice(for suggestion: StatementImport.Suggestion, in existing: [Category]) -> UUID? {
        let type: CategoryType = suggestion.isIncome ? .income : .expense
        for candidate in [suggestion.bankCategory, suggestion.payee].compactMap({ $0 }) {
            if let match = existing.first(where: { $0.categoryType == type && DefaultCategories.titleMatches($0.title, candidate) }) {
                return match.id
            }
        }
        let def = DefaultCategories.matching(bankCategory: suggestion.bankCategory,
                                             payee: suggestion.payee, type: type)
            ?? DefaultCategories.generic(for: type)
        return def.flatMap { DefaultCategories.sentinelID(forKey: $0.key) }
    }

    /// Resolve the chosen target to an index in `updated`, creating
    /// the category when needed: a real id reuses it, a sentinel
    /// creates (or reuses) the default, nil reuses an existing
    /// category with the same title or creates a plain new one.
    private func targetIndex(for suggestion: StatementImport.Suggestion, in updated: inout [Category]) -> Int {
        let type: CategoryType = suggestion.isIncome ? .income : .expense
        if let chosen = categoryChoice[suggestion.id] ?? nil {
            if let index = updated.firstIndex(where: { $0.id == chosen }) { return index }
            if let key = DefaultCategories.defaultKey(forSentinel: chosen),
               let def = DefaultCategories.def(forKey: key) {
                if let existing = updated.firstIndex(where: { $0.categoryType == type && DefaultCategories.titleMatches($0.title, def.title) }) {
                    return existing
                }
                updated.append(DefaultCategories.category(for: def))
                return updated.count - 1
            }
        }
        let title = suggestion.bankCategory ?? suggestion.payee
        if let index = updated.firstIndex(where: { $0.categoryType == type && DefaultCategories.titleMatches($0.title, title) }) {
            return index
        }
        updated.append(Category(title: title, subcategories: [], categoryType: type))
        return updated.count - 1
    }

    private func apply() {
        var updated = categoryData.categories
        for suggestion in suggestions where selected.contains(suggestion.id) {
            let row = Subcategory(name: suggestion.payee, value: abs(suggestion.amount))
            let index = targetIndex(for: suggestion, in: &updated)
            // Avoid adding the same payee twice.
            if !updated[index].subcategories.contains(where: { $0.name == row.name }) {
                updated[index].subcategories.append(row)
            }
            updated[index] = preparingImportedCategory(updated[index])
        }
        categoryData.categories = updated
        didApply = true
        dismiss()
    }
}

/// Section header with a select-all / clear pair, so a whole
/// confidence tier can be accepted or rejected in one tap.
private struct SectionHeader: View {
    let title: String
    let count: Int
    let selectedCount: Int
    let onSelectAll: () -> Void
    let onSelectNone: () -> Void

    var body: some View {
        HStack {
            Text("\(title) (\(count))")
                .font(.headline)
                .foregroundStyle(.primary)
            Spacer()
            if selectedCount != count {
                Button(EconomyLocale.isSwedish ? "Alla" : "All", action: onSelectAll)
                    .font(.caption)
            }
            if selectedCount > 0 {
                Button(EconomyLocale.isSwedish ? "Inga" : "None", action: onSelectNone)
                    .font(.caption)
            }
        }
        .padding(.vertical, 2)
    }
}

private struct SuggestionRow: View {
    let suggestion: StatementImport.Suggestion
    let isSelected: Bool
    @Binding var categoryChoice: UUID?
    let categories: [Category]
    let onToggle: (Bool) -> Void

    private var sv: Bool { EconomyLocale.isSwedish }

    /// Defaults not already present under this type — shown so the
    /// user can file a suggestion into a shared category instead of
    /// creating a new one per payee.
    private var missingDefaults: [DefaultCategoryDef] {
        DefaultCategories.missing(from: categories, type: suggestion.isIncome ? .income : .expense)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle(isOn: Binding(get: { isSelected }, set: onToggle)) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(suggestion.payee).fontWeight(.medium)
                        Text(metaLine).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(formattedAmount).fontWeight(.semibold)
                        .foregroundStyle(suggestion.isIncome ? .green : .primary)
                }
            }
            if isSelected {
                Picker(sv ? "Kategori" : "Category", selection: $categoryChoice) {
                    Text(sv ? "Ny kategori" : "New category").tag(UUID?.none)
                    Section(sv ? "Standard" : "Defaults") {
                        ForEach(missingDefaults) { def in
                            if let sentinel = DefaultCategories.sentinelID(forKey: def.key) {
                                Text(def.title).tag(UUID?.some(sentinel))
                            }
                        }
                    }
                    Section(sv ? "Mina" : "Mine") {
                        ForEach(categories) { category in
                            Text(category.title.isEmpty ? "–" : category.title).tag(UUID?.some(category.id))
                        }
                    }
                }
                .pickerStyle(.menu)
                .disabled(categories.isEmpty && missingDefaults.isEmpty)
            }
        }
        .padding(.vertical, 2)
    }

    private var metaLine: String {
        var parts: [String] = []
        if let bankCategory = suggestion.bankCategory { parts.append(bankCategory) }
        parts.append(suggestion.singleOccurrence
                     ? (sv ? "1 månad" : "1 month")
                     : String(format: sv ? "%d gånger" : "%d times", suggestion.occurrences))
        parts.append(suggestion.confidence == .high ? (sv ? "säker" : "likely")
                     : suggestion.confidence == .medium ? (sv ? "möjligen" : "maybe")
                     : (sv ? "osäker" : "uncertain"))
        return parts.joined(separator: " · ")
    }

    private var formattedAmount: String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.groupingSeparator = sv ? " " : ","
        let value = f.string(from: NSNumber(value: abs(suggestion.amount))) ?? "\(abs(suggestion.amount))"
        return (suggestion.isIncome ? "+ " : "− ") + value + " kr"
    }
}
#endif
