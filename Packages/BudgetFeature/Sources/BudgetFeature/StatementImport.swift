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
    /// (what many Swedish banks still export, e.g. Nordea).
    public static func decode(_ data: Data) -> String? {
        if let s = String(data: data, encoding: .utf8) { return s }
        // CFStringEncoding.windows1252 == 0x0500
        let windows1252 = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(0x0500)))
        return String(data: data, encoding: windows1252)
    }

    // MARK: - CSV parsing

    /// Parse a statement CSV. Accepts `;` or `,` delimiters, quoted
    /// fields, and header names in Swedish or English. Amounts may use
    /// decimal comma or dot, with thousands separators.
    public static func parse(_ text: String) throws -> [StatementTransaction] {
        let lines = text
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        guard let headerLine = lines.first else { throw StatementParseError.empty }

        let delimiter: Character = headerLine.components(separatedBy: ";").count >= headerLine.components(separatedBy: ",").count ? ";" : ","
        let headers = splitCSV(headerLine, delimiter: delimiter)
            .map { normalizeHeader($0) }
        guard !headers.isEmpty else { throw StatementParseError.noHeader }

        guard let dateIdx = headers.firstIndex(where: { ["datum", "date", "bokforingsdatum", "bookingdate"].contains($0) }),
              let payeeIdx = headers.firstIndex(where: { ["text", "payee", "beskrivning", "description", "mottagare", "namn", "name"].contains($0) }),
              let amountIdx = headers.firstIndex(where: { ["belopp", "amount", "summa", "belopp kr"].contains($0) }) else {
            throw StatementParseError.missingColumns
        }
        let categoryIdx = headers.firstIndex(where: { ["kategori", "category", "underkategori", "subcategory"].contains($0) })
        let saldoIdx = headers.firstIndex(where: { ["saldo", "balance"].contains($0) })

        var transactions: [StatementTransaction] = []
        var previousSaldo: Double?
        for line in lines.dropFirst() {
            let fields = splitCSV(line, delimiter: delimiter)
            guard fields.count > max(dateIdx, payeeIdx, amountIdx) else { continue }
            guard let date = parseDate(fields[dateIdx]),
                  let rawAmount = parseAmount(fields[amountIdx]) else { continue }
            let payee = fields[payeeIdx].trimmingCharacters(in: .whitespaces)
            guard !payee.isEmpty else { continue }
            let bankCategory = categoryIdx.flatMap { idx in
                fields.indices.contains(idx) ? fields[idx].trimmingCharacters(in: .whitespaces) : nil
            }.flatMap { $0.isEmpty ? nil : $0 }
            // Nordea exports unsigned Belopp; infer the sign from the
            // Saldo movement (expense = balance went down). Rows that
            // are already signed keep their sign. First row without a
            // previous balance falls back to the category heuristic.
            var amount = rawAmount
            let saldo = saldoIdx.flatMap { idx in
                fields.indices.contains(idx) ? parseSaldo(fields[idx]) : nil
            }
            if amount >= 0, let saldo, let previousSaldo {
                amount = saldo >= previousSaldo ? amount : -amount
            } else if amount >= 0, saldo != nil, previousSaldo == nil, let bankCategory, isIncomeCategory(bankCategory) == false {
                amount = -amount
            }
            if let saldo { previousSaldo = saldo }
            transactions.append(StatementTransaction(date: date, payee: payee, amount: amount, bankCategory: bankCategory))
        }
        return transactions
    }

    public static func parse(_ data: Data) throws -> [StatementTransaction] {
        guard let text = decode(data) else { throw StatementParseError.empty }
        return try parse(text)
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
        let s = raw.trimmingCharacters(in: .whitespaces)
        for format in ["yyyy-MM-dd", "dd/MM/yyyy", "dd-MM-yyyy", "dd.MM.yyyy", "yyyy/MM/dd"] {
            let f = DateFormatter()
            f.locale = Locale(identifier: "sv_SE")
            f.dateFormat = format
            if let d = f.date(from: s) { return d }
        }
        return nil
    }

    /// Full-precision amount for Saldo comparisons (keeps öre).
    static func parseSaldo(_ raw: String) -> Double? {
        var s = raw.trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: "\u{00A0}", with: "")
            .replacingOccurrences(of: " ", with: "")
        guard !s.isEmpty else { return nil }
        if s.contains(",") && s.contains(".") {
            if s.lastIndex(of: ",")! > s.lastIndex(of: ".")! {
                s = s.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
            } else {
                s = s.replacingOccurrences(of: ",", with: "")
            }
        } else if s.contains(",") {
            s = s.replacingOccurrences(of: ",", with: ".")
        }
        return Double(s)
    }

    private static func isIncomeCategory(_ category: String) -> Bool {
        let c = category.lowercased().folding(options: [.diacriticInsensitive], locale: nil)
        return ["lön", "pension", "inkomst", "salary", "income", "overforing fran", "överföring från"].contains { c.contains($0.folding(options: [.diacriticInsensitive], locale: nil)) }
    }

    /// "1 234,56" / "-57,00" / "42500.00" / "12,345.67" -> whole kronor.
    static func parseAmount(_ raw: String) -> Int? {
        var s = raw.trimmingCharacters(in: .whitespaces)
        s = s.replacingOccurrences(of: "\u{00A0}", with: "")
            .replacingOccurrences(of: " ", with: "")
        guard !s.isEmpty else { return nil }
        let hasComma = s.contains(",")
        let hasDot = s.contains(".")
        if hasComma && hasDot {
            // Last separator is the decimal one.
            if s.lastIndex(of: ",")! > s.lastIndex(of: ".")! {
                s = s.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
            } else {
                s = s.replacingOccurrences(of: ",", with: "")
            }
        } else if hasComma {
            s = s.replacingOccurrences(of: ",", with: ".")
        }
        guard let value = Double(s) else { return nil }
        return Int(value.rounded())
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
    public static func detectRecurring(in transactions: [StatementTransaction]) -> [Suggestion] {
        guard !transactions.isEmpty else { return [] }
        let calendar = Calendar(identifier: .gregorian)

        var groups: [String: (display: String, items: [StatementTransaction])] = [:]
        for t in transactions {
            let key = t.payee.uppercased().folding(options: [.diacriticInsensitive], locale: nil)
                .components(separatedBy: .whitespacesAndNewlines)
                .filter { !$0.isEmpty }.joined(separator: " ")
            groups[key, default: (display: t.payee, items: [])].items.append(t)
        }

        let allMonths = Set(transactions.map { monthKey($0.date, calendar: calendar) })
        let singleMonthStatement = allMonths.count == 1

        var suggestions: [Suggestion] = []
        for (key, group) in groups {
            let items = group.items.sorted { $0.date < $1.date }
            let distinctMonths = Set(items.map { monthKey($0.date, calendar: calendar) }).count

            if singleMonthStatement {
                guard items.count >= 1 else { continue }
                suggestions.append(makeSuggestion(key: key, display: group.display, items: items, singleOccurrence: true, confidence: .low))
                continue
            }
            guard distinctMonths >= 2, items.count >= 2 else { continue }

            // Pair each item with the NEXT one (from: earlier, to: later).
            let gaps = zip(items, items.dropFirst()).map { pair in calendar.dateComponents([.day], from: pair.0.date, to: pair.1.date).day ?? 0 }
            let monthlyGaps = gaps.filter { (20...45).contains($0) }
            let isMonthly = gaps.isEmpty || Double(monthlyGaps.count) >= Double(gaps.count) * 0.5
            // A missed month (e.g. only Jan + Mar on the 1st) still counts
            // as monthly when every occurrence lands on the same day.
            let daysOfMonth = items.map { calendar.component(.day, from: $0.date) }
            let sameDayOfMonth = !daysOfMonth.isEmpty && daysOfMonth.max()! - daysOfMonth.min()! <= 3
            let isMonthlyWithGap = !gaps.isEmpty && gaps.allSatisfy { (20...62).contains($0) } && sameDayOfMonth
            guard isMonthly || isMonthlyWithGap else { continue }

            let amounts = items.map(\.amount).sorted()
            let spread = amounts.last! - amounts.first!
            let confidence: Suggestion.Confidence =
                isMonthlyWithGap && !isMonthly ? .medium
                : spread <= max(10, abs(amounts[amounts.count / 2]) / 20) ? .high : .medium
            suggestions.append(makeSuggestion(key: key, display: group.display, items: items, singleOccurrence: false, confidence: confidence))
        }
        return suggestions.sorted { $0.firstDate < $1.firstDate }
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
