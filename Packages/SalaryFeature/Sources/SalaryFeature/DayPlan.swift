#if canImport(SwiftUI)
import SwiftUI
import EconomyKit
import Foundation

/// En planerad dag med uttag i procent (25/50/75/100)
struct DayPlan: Hashable {
    var date: Date
    var coverage: Int
}

enum DayPlans {
    static let levels = [25, 50, 75, 100]
    static let hoursForLevel: [Int: String] = [100: "8h", 75: "6h", 50: "4h", 25: "2h"]

    private static func makeFormatter() -> DateFormatter {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "sv_SE")
        return f
    }

    /// Läser "yyyy-MM-dd:uttag"-stränger (gamla "yyyy-MM-dd" räknas som 100 %)
    static func load(from string: String, calendar: Calendar) -> [DayPlan] {
        let formatter = makeFormatter()
        formatter.calendar = calendar
        return string.components(separatedBy: ",").compactMap { item in
            let parts = item.components(separatedBy: ":")
            guard let dateStr = parts.first,
                  let date = formatter.date(from: dateStr) else { return nil }
            let coverage = parts.count >= 2 ? (Int(parts[1]) ?? 100) : 100
            return DayPlan(date: date, coverage: coverage)
        }
    }

    static func save(_ plans: [DayPlan], calendar: Calendar) -> String {
        let formatter = makeFormatter()
        formatter.calendar = calendar
        return plans
            .sorted { $0.date < $1.date }
            .map { formatter.string(from: $0.date) + ":" + String($0.coverage) }
            .joined(separator: ",")
    }

    /// Mest förekommande antal planerade dagar per vecka (7 om inga dagar planeras)
    static func daysPerWeek(_ plans: [DayPlan], calendar: Calendar) -> Int {
        guard !plans.isEmpty else { return 7 }
        var weeks: [Int: Set<Date>] = [:]
        for plan in plans {
            let comps = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: plan.date)
            let key = (comps.yearForWeekOfYear ?? 0) * 100 + (comps.weekOfYear ?? 0)
            weeks[key, default: []].insert(plan.date)
        }
        var counts: [Int: Int] = [:]
        for days in weeks.values {
            counts[days.count, default: 0] += 1
        }
        // Mest förekommande; vid oavgörande välj det högre antalet
        return counts.max { a, b in
            if a.value != b.value { return a.value < b.value }
            return a.key < b.key
        }?.key ?? 7
    }

    /// Genomsnittligt uttag i procent (100 om inga dagar planeras)
    static func averageCoverage(_ plans: [DayPlan]) -> Int {
        guard !plans.isEmpty else { return 100 }
        return plans.map(\.coverage).reduce(0, +) / plans.count
    }
}

#endif
