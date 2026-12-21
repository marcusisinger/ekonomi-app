import Foundation

// Pure bank-statement CSV parsing and recurring-expense detection.
// No SwiftUI here so it is unit-testable; the review UI lives in
// StatementImportView.swift.

public struct StatementTransaction: Equatable, Sendable {
    public var date: Date
    public var payee: String
    /// Signed amount in whole kronor (rounded from öre).
    public var amount: Int
    /// Bank-assigned category (e.g. Nordea's "Kategori"), if present.
    public var bankCategory: String?

    public init(date: Date, payee: String, amount: Int, bankCategory: String? = nil) {
        self.date = date
        self.payee = payee
        self.amount = amount
        self.bankCategory = bankCategory
    }
}

public enum StatementParseError: Error, Equatable {
    case empty
    case noHeader
    case missingColumns
}

public enum StatementImport {

    // MARK: - Decoding

    /// Decode bank-export bytes: UTF-8 first, fall back to Windows-1252
    /// (what many Swedish banks still export, e.g. Nordea), then ISO Latin-1.
    public static func decode(_ data: Data) -> String? {
        if let s = String(data: data, encoding: .utf8) { return stripBOM(s) }
        // CFStringEncoding.windows1252 == 0x0500, isolatin1 == 0x08000100
        for encoding in [CFStringEncoding(0x0500), CFStringEncoding(0x08000100)] {
            let enc = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(encoding))
            if let s = String(data: data, encoding: enc) { return stripBOM(s) }
        }
        return nil
    }

    private static func stripBOM(_ s: String) -> String {
        s.hasPrefix("\u{FEFF}") ? String(s.dropFirst()) : s
    }

    // MARK: - CSV parsing

    /// Parse a statement CSV. Delimiters `;`, `,`, tab, or `|` are
    /// auto-detected; the header row may be preceded by a few title
    /// rows. Header names are matched loosely in Swedish or English
    /// (date / payee / amount, or split debit + credit columns).
    /// Amounts may use decimal comma or dot, thousands separators,
    /// parentheses for negatives, or a trailing minus.
    public static func parse(_ text: String) throws -> [StatementTransaction] {
        let lines = stripBOM(text)
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        guard !lines.isEmpty else { throw StatementParseError.empty }

        // Find the first line that looks like a header (exports often
        // start with a bank name / account title).
        var headerIndex: Int?
        var mapping: ColumnMapping?
        for idx in lines.indices.prefix(5) {
            if let found = mapColumns(lines[idx]) { headerIndex = idx; mapping = found; break }
        }
        guard let headerIndex, let mapping else { throw StatementParseError.missingColumns }

        var transactions: [StatementTransaction] = []
        var previousSaldo: Double?
        for line in lines.dropFirst(headerIndex + 1) {
            let fields = splitCSV(line, delimiter: mapping.delimiter)
            guard let date = field(fields, mapping.dateIdx).flatMap(parseDate) else { continue }
            guard let payee = field(fields, mapping.payeeIdx), !payee.isEmpty else { continue }
            let bankCategory = mapping.categoryIdx.flatMap { field(fields, $0) }
            // Signed amount: single column, or credit - debit from
            // split columns (both usually exported as positive values).
            var signed: Int?
            if let amountIdx = mapping.amountIdx {
                signed = field(fields, amountIdx).flatMap(parseAmount)
            } else if let debitIdx = mapping.debitIdx, let creditIdx = mapping.creditIdx {
                let debitRaw = field(fields, debitIdx)
                let creditRaw = field(fields, creditIdx)
                guard debitRaw != nil || creditRaw != nil else { continue }
                signed = (creditRaw.flatMap(parseAmount) ?? 0) - (debitRaw.flatMap(parseAmount) ?? 0)
            }
            guard let amount = signed else { continue }
            signed = amount
            let saldo = mapping.saldoIdx.flatMap { field(fields, $0).flatMap(parseSaldo) }
            // Nordea exports unsigned Belopp; infer the sign from the
            // Saldo movement (expense = balance went down). Rows that
            // are already signed keep their sign. First row without a
            // previous balance falls back to the category heuristic.
            if signed! >= 0, let saldo, let previousSaldo {
                signed = saldo >= previousSaldo ? signed : -signed!
            } else if signed! >= 0, saldo != nil, previousSaldo == nil, let bankCategory, !isIncomeCategory(bankCategory) {
                signed = -signed!
            }
            if let saldo { previousSaldo = saldo }
            transactions.append(StatementTransaction(date: date, payee: payee, amount: signed!, bankCategory: bankCategory))
        }
        return transactions
    }

    public static func parse(_ data: Data) throws -> [StatementTransaction] {
        guard let text = decode(data) else { throw StatementParseError.empty }
        return try parse(text)
    }

    private struct ColumnMapping {
        var delimiter: Character
        var dateIdx: Int
        var payeeIdx: Int
        var amountIdx: Int?
        var debitIdx: Int?
        var creditIdx: Int?
        var categoryIdx: Int?
        var saldoIdx: Int?
    }

    private static func field(_ fields: [String], _ idx: Int?) -> String? {
        guard let idx, fields.indices.contains(idx) else { return nil }
        let value = fields[idx].trimmingCharacters(in: .whitespaces)
        return value.isEmpty ? nil : value
    }

    /// Pick the delimiter with the most occurrences (ties prefer `;`).
    private static func detectDelimiter(_ line: String) -> Character {
        let candidates: [Character] = [";", ",", "\t", "|"]
        var best = candidates[0]
        var bestCount = -1
        for candidate in candidates {
            let count = line.components(separatedBy: String(candidate)).count
            if count > bestCount { best = candidate; bestCount = count }
        }
        return best
    }

    /// Map normalized header names to column indices, or nil if the
    /// line has no recognizable date + payee + amount columns.
    private static func mapColumns(_ line: String) -> ColumnMapping? {
        let delimiter = detectDelimiter(line)
        let headers = splitCSV(line, delimiter: delimiter).map(normalizeHeader)
        guard headers.count >= 2 else { return nil }
        func first(_ predicate: (String) -> Bool) -> Int? {
            headers.firstIndex(where: predicate)
        }
        let dateIdx = first { $0.contains("datum") || $0.contains("date") || $0.contains("booking") || $0.contains("transaktions") || $0 == "d" }
        let debitIdx = first { $0.contains("debit") || $0.contains("utgaende") || $0.contains("withdrawal") || $0.contains("outgoing") || $0 == "ut" }
        let creditIdx = first { $0.contains("credit") || $0.contains("ingaende") || $0.contains("deposit") || $0.contains("incoming") || $0 == "in" }
        // Single amount column, but not a debit/credit column itself.
        let amountIdx = first { header in
            header != debitIdx.map { headers[$0] } && header != creditIdx.map { headers[$0] }
                && (header.contains("belopp") || header.contains("amount") || header.contains("summa") || header.contains("total") || header.contains("value"))
        }
        let payeeIdx = first { $0.contains("text") || $0.contains("payee") || $0.contains("description") || $0.contains("merchant") || $0.contains("motpart") || $0.contains("beskrivning") || $0.contains("mottagare") || $0.contains("counterparty") || $0.contains("details") || $0.contains("namn") || $0.contains("name") || $0.contains("foretag") }
        guard let dateIdx, let payeeIdx, amountIdx != nil || (debitIdx != nil && creditIdx != nil) else { return nil }
        return ColumnMapping(delimiter: delimiter, dateIdx: dateIdx, payeeIdx: payeeIdx,
                             amountIdx: amountIdx, debitIdx: debitIdx, creditIdx: creditIdx,
                             categoryIdx: first { $0.contains("kategori") || $0.contains("category") || $0.contains("subcategory") },
                             saldoIdx: first { $0.contains("saldo") || $0.contains("balance") })
    }

    private static func normalizeHeader(_ raw: String) -> String {
        raw.lowercased()
            .folding(options: [.diacriticInsensitive], locale: nil)
            .trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: " ", with: "")
    }

    /// Split one CSV line, honoring double-quoted fields ("" = quote).
    /// Index-based so the character after a closing quote is never
    /// swallowed (an iterator `next()` peek used to eat the delimiter).
    static func splitCSV(_ line: String, delimiter: Character) -> [String] {
        let chars = Array(line)
        var fields: [String] = []
        var current = ""
        var inQuotes = false
        var i = 0
        while i < chars.count {
            let ch = chars[i]
            if inQuotes {
                if ch == "\"" {
                    if i + 1 < chars.count, chars[i + 1] == "\"" {
                        current.append("\"")
                        i += 2
                        continue
                    }
                    inQuotes = false
                } else {
                    current.append(ch)
                }
            } else if ch == "\"" && current.isEmpty {
                inQuotes = true
            } else if ch == delimiter {
                fields.append(current)
                current = ""
            } else {
                current.append(ch)
            }
            i += 1
        }
        fields.append(current)
        return fields
    }

    static func parseDate(_ raw: String) -> Date? {
        var s = raw.trimmingCharacters(in: .whitespaces)
        if s.contains("T") { s = s.components(separatedBy: "T").first ?? s }
        let formats: [(String, String)] = [
            ("yyyy-MM-dd", "sv_SE"), ("dd/MM/yyyy", "sv_SE"), ("dd-MM-yyyy", "sv_SE"),
            ("dd.MM.yyyy", "sv_SE"), ("yyyy/MM/dd", "sv_SE"), ("yyyyMMdd", "sv_SE"),
            ("dd-MM-yy", "sv_SE"), ("dd/MM/yy", "sv_SE"), ("yyyy-MM-dd HH:mm:ss", "sv_SE"),
            ("dd MMM yyyy", "en_GB"), ("d MMM yyyy", "en_GB"), ("MMM d, yyyy", "en_US"),
        ]
        for (format, localeID) in formats {
            let f = DateFormatter()
            f.locale = Locale(identifier: localeID)
            f.dateFormat = format
            if let d = f.date(from: s) { return d }
        }
        return nil
    }

    /// Normalize a Swedish/English number string to a Double, or nil.
    /// Handles parentheses and trailing minus for negatives, currency
    /// suffixes, spaces/NBSP thousands, and decimal comma or dot.
    static func normalizeNumber(_ raw: String) -> Double? {
        var s = raw.trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: "\u{FEFF}", with: "")
            .replacingOccurrences(of: "\u{00A0}", with: "")
        guard !s.isEmpty else { return nil }
        var negative = false
        if s.hasPrefix("("), s.hasSuffix(")") {
            negative = true
            s = String(s.dropFirst().dropLast())
        }
        if s.hasSuffix("-") { negative.toggle(); s.removeLast() }
        if s.hasPrefix("-") { negative.toggle(); s.removeFirst() }
        else if s.hasPrefix("+") { s.removeFirst() }
        // Drop currency symbols / words, keeping digits and separators.
        s = s.filter { $0.isNumber || $0 == "." || $0 == "," }
        guard !s.isEmpty else { return nil }
        if s.contains(",") && s.contains(".") {
            // Last separator is the decimal one.
            if s.lastIndex(of: ",")! > s.lastIndex(of: ".")! {
                s = s.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
            } else {
                s = s.replacingOccurrences(of: ",", with: "")
            }
        } else if s.contains(",") {
            s = s.replacingOccurrences(of: ",", with: ".")
        }
        guard let value = Double(s) else { return nil }
        return negative ? -value : value
    }

    /// Full-precision amount for Saldo comparisons (keeps öre).
    static func parseSaldo(_ raw: String) -> Double? {
        normalizeNumber(raw)
    }

    private static func isIncomeCategory(_ category: String) -> Bool {
        let c = category.lowercased().folding(options: [.diacriticInsensitive], locale: nil)
        return ["lön", "pension", "inkomst", "salary", "income", "overforing fran", "överföring från"].contains { c.contains($0.folding(options: [.diacriticInsensitive], locale: nil)) }
    }

    /// "1 234,56" / "-57,00" / "42500.00" / "12,345.67" / "(8500,00)" -> whole kronor.
    static func parseAmount(_ raw: String) -> Int? {
        normalizeNumber(raw).map { Int($0.rounded()) }
    }

    // MARK: - Recurrence detection

    public struct Suggestion: Equatable, Sendable, Identifiable {
        public var id: String { payeeKey }
        public var payee: String
        public var payeeKey: String
        /// Median monthly amount in whole kronor, signed.
        public var amount: Int
        public var isIncome: Bool
        public var occurrences: Int
        public var firstDate: Date
        public var lastDate: Date
        public var bankCategory: String?
        /// True when the statement covers a single month, so no
        /// recurrence could be proven — grouped payees only.
        public var singleOccurrence: Bool
        public var confidence: Confidence

        public enum Confidence: Equatable, Sendable {
            case high, medium, low
        }
    }

    /// Group transactions by payee and find monthly recurrences.
    /// A group qualifies with >= 2 occurrences in distinct months and
    /// most successive gaps between 20 and 45 days. A statement that
    /// covers exactly one calendar month returns every grouped payee
    /// instead, flagged `singleOccurrence`.
    ///
    /// When payee grouping fails — no category column and a generic
    /// payee like "KORTKÖP" hiding several bills — a second pass
    /// groups by amount (within a few percent) and day of month,
    /// which still identifies fixed bills.
    public static func detectRecurring(in transactions: [StatementTransaction]) -> [Suggestion] {
        guard !transactions.isEmpty else { return [] }
        let calendar = Calendar(identifier: .gregorian)

        var groups: [String: (display: String, items: [StatementTransaction])] = [:]
        for t in transactions {
            let key = payeeKey(for: t.payee)
            groups[key, default: (display: t.payee, items: [])].items.append(t)
        }

        let allMonths = Set(transactions.map { monthKey($0.date, calendar: calendar) })
        let singleMonthStatement = allMonths.count == 1

        var suggestions: [Suggestion] = []
        for (key, group) in groups {
            let items = group.items.sorted { $0.date < $1.date }
            let distinctMonths = Set(items.map { monthKey($0.date, calendar: calendar) }).count

            if singleMonthStatement {
                guard !items.isEmpty else { continue }
                suggestions.append(makeSuggestion(key: key, display: group.display, items: items, singleOccurrence: true, confidence: .low))
                continue
            }
            guard distinctMonths >= 2, items.count >= 2 else { continue }

            let (isMonthly, isMonthlyWithGap) = monthlyPattern(items, calendar: calendar)
            guard isMonthly || isMonthlyWithGap else { continue }
            suggestions.append(makeSuggestion(key: key, display: group.display, items: items,
                                              singleOccurrence: false,
                                              confidence: confidenceFor(items: items, monthlyWithGap: isMonthlyWithGap && !isMonthly)))
        }
        if !singleMonthStatement {
            suggestions += amountDaySuggestions(in: transactions, calendar: calendar, excluding: suggestions)
        }
        return suggestions.sorted { $0.firstDate < $1.firstDate }
    }

    private static func payeeKey(for payee: String) -> String {
        payee.uppercased().folding(options: [.diacriticInsensitive], locale: nil)
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// Monthly check: most successive gaps 20...45 days, or all gaps
    /// 20...62 days on the same day of month (±3, a missed month).
    private static func monthlyPattern(_ items: [StatementTransaction], calendar: Calendar) -> (monthly: Bool, withGap: Bool) {
        guard items.count >= 2 else { return (false, false) }
        let gaps = zip(items, items.dropFirst()).map { pair in calendar.dateComponents([.day], from: pair.0.date, to: pair.1.date).day ?? 0 }
        let monthlyGaps = gaps.filter { (20...45).contains($0) }
        let monthly = Double(monthlyGaps.count) >= Double(gaps.count) * 0.5
        let daysOfMonth = items.map { calendar.component(.day, from: $0.date) }
        let sameDay = !daysOfMonth.isEmpty && daysOfMonth.max()! - daysOfMonth.min()! <= 3
        let withGap = !monthly && gaps.allSatisfy { (20...62).contains($0) } && sameDay
        return (monthly, withGap)
    }

    private static func confidenceFor(items: [StatementTransaction], monthlyWithGap: Bool) -> Suggestion.Confidence {
        if monthlyWithGap { return .medium }
        let amounts = items.map(\.amount).sorted()
        let spread = amounts.last! - amounts.first!
        return spread <= max(10, abs(amounts[amounts.count / 2]) / 20) ? .high : .medium
    }

    /// Second pass for statements without useful payees/categories:
    /// cluster transactions by sign + day-of-month (±3) + similar
    /// amount (within 3% or 25 kr), then apply the same monthly-gap
    /// test. Clusters already covered by a payee suggestion are skipped.
    private static func amountDaySuggestions(in transactions: [StatementTransaction], calendar: Calendar, excluding covered: [Suggestion]) -> [Suggestion] {
        // Drop transactions whose payee already produced a
        // suggestion — this pass targets payees that did not.
        let coveredKeys = Set(covered.map(\.payeeKey))
        let remaining = transactions.filter { !coveredKeys.contains(payeeKey(for: $0.payee)) }
        guard remaining.count >= 2 else { return [] }

        var results: [Suggestion] = []
        // Group by sign and day-of-month bucket (day ±3 via rounding
        // to the nearest of 1, 8, 15, 22, 29 is too coarse; instead
        // bucket by the day itself and merge neighbours below).
        let byDay: [Int: [StatementTransaction]] = Dictionary(grouping: remaining) { calendar.component(.day, from: $0.date) }
        // Merge day buckets whose days differ by <= 3, smallest first.
        var merged: [[StatementTransaction]] = []
        for day in byDay.keys.sorted() {
            if let last = merged.last, day - calendar.component(.day, from: last.first!.date) <= 3 {
                merged[merged.count - 1].append(contentsOf: byDay[day]!)
            } else {
                merged.append(byDay[day] ?? [])
            }
        }
        for bucket in merged {
            // Split by sign, then cluster amounts by tolerance.
            for isPositive in [true, false] {
                let signed = bucket.filter { ($0.amount >= 0) == isPositive }.sorted { $0.amount < $1.amount }
                var cluster: [StatementTransaction] = []
                func flush(_ cluster: [StatementTransaction]) {
                    guard cluster.count >= 2 else { return }
                    let items = cluster.sorted { $0.date < $1.date }
                    guard Set(items.map { monthKey($0.date, calendar: calendar) }).count >= 2 else { return }
                    let (isMonthly, isMonthlyWithGap) = monthlyPattern(items, calendar: calendar)
                    guard isMonthly || isMonthlyWithGap else { return }
                    let amounts = items.map(\.amount).sorted()
                    let median = amounts[amounts.count / 2]
                    // Prefer the most common payee as display name; if
                    // all payees are identical the payee pass would
                    // already have found it, so this is a mixed-payee
                    // cluster — label it by amount and day.
                    let display = mostCommonPayee(in: items) ?? "\(abs(median)) kr"
                    let key = "AMOUNT-\(abs(median))-DOM\(calendar.component(.day, from: items.first!.date))"
                    results.append(makeSuggestion(key: key, display: display, items: items,
                                                  singleOccurrence: false,
                                                  confidence: confidenceFor(items: items, monthlyWithGap: isMonthlyWithGap && !isMonthly)))
                }
                for t in signed {
                    if let last = cluster.last, abs(t.amount - last.amount) > max(25, abs(last.amount) * 3 / 100) {
                        flush(cluster); cluster = []
                    }
                    cluster.append(t)
                }
                flush(cluster)
            }
        }
        return results
    }

    private static func mostCommonPayee(in items: [StatementTransaction]) -> String? {
        var counts: [String: Int] = [:]
        for item in items { counts[item.payee, default: 0] += 1 }
        // Only trust a display name when one payee dominates.
        guard let top = counts.max(by: { $0.value < $1.value }), Double(top.value) >= Double(items.count) * 0.6 else { return nil }
        return top.key
    }

    private static func monthKey(_ date: Date, calendar: Calendar) -> DateComponents {
        calendar.dateComponents([.year, .month], from: date)
    }

    private static func makeSuggestion(key: String, display: String, items: [StatementTransaction], singleOccurrence: Bool, confidence: Suggestion.Confidence) -> Suggestion {
        let amounts = items.map(\.amount).sorted()
        let median = amounts.count % 2 == 1
            ? amounts[amounts.count / 2]
            : (amounts[amounts.count / 2 - 1] + amounts[amounts.count / 2]) / 2
        // Majority bank category, if any.
        var counts: [String: Int] = [:]
        for item in items { if let c = item.bankCategory { counts[c, default: 0] += 1 } }
        let bankCategory = counts.max(by: { $0.value < $1.value })?.key
        return Suggestion(
            payee: display,
            payeeKey: key,
            amount: median,
            isIncome: median >= 0,
            occurrences: items.count,
            firstDate: items.first!.date,
            lastDate: items.last!.date,
            bankCategory: bankCategory,
            singleOccurrence: singleOccurrence,
            confidence: confidence)
    }
}
