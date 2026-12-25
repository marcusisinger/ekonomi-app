#if canImport(SwiftUI)
import SwiftUI
import EconomyKit
import Observation

/// Shared calculation settings across all tabs (Skatt / Lön / Föräldrapenning).
/// Values are persisted to UserDefaults using the same keys as the previous
/// @AppStorage values, so existing selections survive the migration.
@Observable
public final class CalcSettings {
    /// Shared instance so the Lön tab and the global Settings screen observe
    /// the same object and stay in sync live.
    public static let shared = CalcSettings()

    /// Municipality list for the Settings screen (same JSON as the Skatt tab).
    public static func kommunlista() -> [String] {
        loadJson(filename: "kommuner") ?? []
    }
    private enum Keys {
        static let salary = "salary"
        static let salaryByMember = "salaryByMember"
        static let kyrka  = "kyrka"
        static let fack   = "fack"
        static let kommun = "kommun"
        static let kolumn = "kolumn"
        static let year   = "year"
        static let yearUserSet = "yearUserSet"
    }

    /// True while `init()` restores persisted values, so restoring `år`
    /// does not mark it as a manual user choice.
    private var restoring = false

    /// Månadslön (brutto), shared between the Lön-tab and the Föräldrapenning-tab.
    /// Legacy single value: used when no member is picked, and as the fallback
    /// for a member who has not had their own salary set yet.
    public var salary: Int = 0 { didSet { UserDefaults.standard.set(salary, forKey: Keys.salary) } }

    /// Per-member gross monthly salary, keyed by member UUID string.
    /// The member pick in the top bar is only meaningful because each member
    /// now carries their own salary (used by Lön and Föräldrapenning).
    public var salaryByMember: [String: Int] = [:] {
        didSet {
            if let data = try? JSONEncoder().encode(salaryByMember) {
                UserDefaults.standard.set(data, forKey: Keys.salaryByMember)
            }
        }
    }

    /// Gross monthly salary for a member. Falls back to the legacy shared
    /// `salary` when the member has no own value stored yet.
    public func salary(forMemberID id: UUID?) -> Int {
        if let id, let value = salaryByMember[id.uuidString] { return value }
        return salary
    }

    /// Stores a gross monthly salary for a member (or the legacy shared value
    /// when `id` is nil).
    public func setSalary(_ value: Int, forMemberID id: UUID?) {
        if let id {
            salaryByMember[id.uuidString] = value
        } else {
            salary = value
        }
    }
    public var kyrka: Bool = false { didSet { UserDefaults.standard.set(kyrka, forKey: Keys.kyrka) } }
    public var fack: Bool = false { didSet { UserDefaults.standard.set(fack, forKey: Keys.fack) } }
    public var kommun: String = "" { didSet { UserDefaults.standard.set(kommun, forKey: Keys.kommun) } }
    public var kolumn: Int = 1 { didSet { UserDefaults.standard.set(kolumn, forKey: Keys.kolumn) } }
    /// Income year used for tax tables and F-kassa rates. Defaults to the
    /// current year on every launch unless the user has explicitly picked
    /// another year (the Settings stepper) — picking an older year stays
    /// sticky so last year's figures can still be checked.
    public var år: Int = cur_year {
        didSet {
            UserDefaults.standard.set(år, forKey: Keys.year)
            if !restoring { UserDefaults.standard.set(true, forKey: Keys.yearUserSet) }
        }
    }

    public init() {
        restoring = true
        defer { restoring = false }
        let d = UserDefaults.standard
        salary = d.object(forKey: Keys.salary) != nil ? d.integer(forKey: Keys.salary) : 0
        if let data = d.data(forKey: Keys.salaryByMember),
           let saved = try? JSONDecoder().decode([String: Int].self, from: data) {
            salaryByMember = saved
        }
        kyrka  = d.bool(forKey: Keys.kyrka)
        fack   = d.bool(forKey: Keys.fack)
        kommun = d.string(forKey: Keys.kommun) ?? ""
        kolumn = d.object(forKey: Keys.kolumn) != nil ? d.integer(forKey: Keys.kolumn) : 1
        // Never-picked years always follow the calendar; a manual pick
        // (even an older year) is kept as the user left it.
        if d.object(forKey: Keys.year) != nil, d.bool(forKey: Keys.yearUserSet) {
            år = d.integer(forKey: Keys.year)
        } else {
            år = cur_year
        }
    }
}

#endif
