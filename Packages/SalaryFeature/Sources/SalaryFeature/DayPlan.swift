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

    /// Parsar "yyyy-MM-dd" via kalender-komponenter istället för DateFormatter:
    /// varje tap laddar och sparar hela planen, och DateFormatter är dyrt att
    /// skapa och köra per post när planen har ~195 dagar.
    private static func parseDate(_ dateStr: String, calendar: Calendar) -> Date? {
        let parts = dateStr.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3,
              let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]) else { return nil }
        var comps = DateComponents()
        comps.year = year; comps.month = month; comps.day = day
        return calendar.date(from: comps)
    }

    private static func formatDate(_ date: Date, calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// Läser "yyyy-MM-dd:uttag"-stränger (gamla "yyyy-MM-dd" räknas som 100 %)
    static func load(from string: String, calendar: Calendar) -> [DayPlan] {
        return string.components(separatedBy: ",").compactMap { item in
            let parts = item.components(separatedBy: ":")
            guard let dateStr = parts.first,
                  let date = parseDate(dateStr, calendar: calendar) else { return nil }
            let coverage = parts.count >= 2 ? (Int(parts[1]) ?? 100) : 100
            return DayPlan(date: date, coverage: coverage)
        }
    }

    static func save(_ plans: [DayPlan], calendar: Calendar) -> String {
        return plans
            .sorted { $0.date < $1.date }
            .map { formatDate($0.date, calendar: calendar) + ":" + String($0.coverage) }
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
