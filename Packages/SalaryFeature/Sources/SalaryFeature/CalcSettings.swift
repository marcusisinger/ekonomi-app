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
        static let fullTimeSalaryByMember = "fullTimeSalaryByMember"
        static let kyrka  = "kyrka"
        static let kyrkaByMember = "kyrkaByMember"
        static let fack   = "fack"
        static let fackByMember = "fackByMember"
        static let sgiFullTimeByMember = "sgiFullTimeByMember"
        static let hideSgiWarning = "hideSgiWarning"
        static let kommun = "kommun"
        static let kolumn = "kolumn"
        static let year   = "year"
        static let yearUserSet = "yearUserSet"
        static let pensionPresetByMember = "pensionPresetByMember"
        static let pensionCustomRateByMember = "pensionCustomRateByMember"
        static let privatePensionByMember = "privatePensionByMember"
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

    /// Per-member full-time (heltids) gross monthly salary, keyed by member
    /// UUID string. Optional convenience for part-time workers: the monthly
    /// salary stays the single source of truth for tax tables and SGI
    /// (monthly), while the Lön ruler and gross figure show this full-time
    /// value when set. No legacy fallback — nil when unset.
    public var fullTimeSalaryByMember: [String: Int] = [:] {
        didSet {
            if let data = try? JSONEncoder().encode(fullTimeSalaryByMember) {
                UserDefaults.standard.set(data, forKey: Keys.fullTimeSalaryByMember)
            }
        }
    }

    /// Full-time gross monthly salary for a member, or nil when unset.
    public func fullTimeSalary(forMemberID id: UUID?) -> Int? {
        guard let id else { return nil }
        return fullTimeSalaryByMember[id.uuidString]
    }

    /// Stores a full-time salary for a member; passing nil clears it.
    /// Changing an existing value rescales the member's monthly salary by
    /// the same ratio, so the employment degree is preserved (the ruler
    /// edits the full-time salary; the chips edit the degree). First
    /// setting it, or clearing it, leaves the monthly salary untouched.
    public func setFullTimeSalary(_ value: Int?, forMemberID id: UUID?) {
        guard let id else { return }
        if let value {
            if let old = fullTimeSalaryByMember[id.uuidString], old > 0,
               let monthly = salaryByMember[id.uuidString], monthly > 0 {
                salaryByMember[id.uuidString] =
                    Int(round(Double(monthly) * Double(value) / Double(old)))
            }
            fullTimeSalaryByMember[id.uuidString] = value
        } else {
            fullTimeSalaryByMember.removeValue(forKey: id.uuidString)
        }
    }

    /// Implied employment degree (rounded percent) of a monthly salary
    /// against a full-time salary. Nil when either value is missing or
    /// non-positive.
    public static func employmentDegree(monthly: Int, fullTime: Int?) -> Int? {
        guard let fullTime, fullTime > 0, monthly > 0 else { return nil }
        return Int(round(100.0 * Double(monthly) / Double(fullTime)))
    }
    /// Default church-tax flag, used when a member has no own value
    /// stored (and when no member is picked). Per-member overrides live
    /// in `kyrkaByMember`.
    public var kyrka: Bool = false { didSet { UserDefaults.standard.set(kyrka, forKey: Keys.kyrka) } }

    /// Per-member church-tax flag, keyed by member UUID string.
    public var kyrkaByMember: [String: Bool] = [:] {
        didSet {
            if let data = try? JSONEncoder().encode(kyrkaByMember) {
                UserDefaults.standard.set(data, forKey: Keys.kyrkaByMember)
            }
        }
    }

    /// Church-tax flag for a member. Falls back to the shared `kyrka`
    /// when the member has no own value stored yet.
    public func kyrka(forMemberID id: UUID?) -> Bool {
        if let id, let value = kyrkaByMember[id.uuidString] { return value }
        return kyrka
    }

    /// Stores a church-tax flag for a member (or the shared default
    /// when `id` is nil).
    public func setKyrka(_ value: Bool, forMemberID id: UUID?) {
        if let id {
            kyrkaByMember[id.uuidString] = value
        } else {
            kyrka = value
        }
    }

    /// Default parental-pay (föräldralön) flag, used when a member has
    /// no own value stored (and when no member is picked).
    public var fack: Bool = false { didSet { UserDefaults.standard.set(fack, forKey: Keys.fack) } }

    /// Per-member parental-pay flag, keyed by member UUID string.
    public var fackByMember: [String: Bool] = [:] {
        didSet {
            if let data = try? JSONEncoder().encode(fackByMember) {
                UserDefaults.standard.set(data, forKey: Keys.fackByMember)
            }
        }
    }

    /// Parental-pay flag for a member. Falls back to the shared `fack`
    /// when the member has no own value stored yet.
    public func fack(forMemberID id: UUID?) -> Bool {
        if let id, let value = fackByMember[id.uuidString] { return value }
        return fack
    }

    /// Stores a parental-pay flag for a member (or the shared default
    /// when `id` is nil).
    public func setFack(_ value: Bool, forMemberID id: UUID?) {
        if let id {
            fackByMember[id.uuidString] = value
        } else {
            fack = value
        }
    }

    /// Per-member flag: whether föräldrapenningen should be calculated
    /// on the full-time salary (SGI protected at full-time level, e.g.
    /// by filling empty part-time days with föräldrapenning) instead of
    /// the actual part-time salary. Keyed by member UUID string.
    public var sgiFullTimeByMember: [String: Bool] = [:] {
        didSet {
            if let data = try? JSONEncoder().encode(sgiFullTimeByMember) {
                UserDefaults.standard.set(data, forKey: Keys.sgiFullTimeByMember)
            }
        }
    }

    /// Whether to base the föräldrapenning calculation on the full-time
    /// salary. When unset, defaults to using the full-time salary if one
    /// is known — the Fkassa view warns that this assumes the SGI has
    /// been protected at full-time level during part-time work.
    public func sgiUsesFullTime(forMemberID id: UUID?) -> Bool {
        if let id, let value = sgiFullTimeByMember[id.uuidString] { return value }
        return fullTimeSalary(forMemberID: id) != nil
    }

    /// Stores the SGI full-time flag for a member (or the shared default
    /// when `id` is nil — there is no shared default, so a nil id stores
    /// nothing and the fallback above applies).
    public func setSgiUsesFullTime(_ value: Bool, forMemberID id: UUID?) {
        if let id {
            sgiFullTimeByMember[id.uuidString] = value
        }
    }
    /// Per-member company-pension preset kind ("none", "itp1OrSafLo",
    /// "itp2", "kapKL", "custom"), keyed by member UUID string.
    /// The custom rate lives separately in `pensionCustomRateByMember`.
    /// Defaults to `.none` when unset or when no member is picked.
    public var pensionPresetByMember: [String: String] = [:] {
        didSet {
            if let data = try? JSONEncoder().encode(pensionPresetByMember) {
                UserDefaults.standard.set(data, forKey: Keys.pensionPresetByMember)
            }
        }
    }

    /// Custom company-pension rate (fraction, e.g. 0.045) per member,
    /// used only when the preset kind is "custom".
    public var pensionCustomRateByMember: [String: Double] = [:] {
        didSet {
            if let data = try? JSONEncoder().encode(pensionCustomRateByMember) {
                UserDefaults.standard.set(data, forKey: Keys.pensionCustomRateByMember)
            }
        }
    }

    /// Per-member manual private-pension (tilläggspension) saving,
    /// kr/month, keyed by member UUID string. Defaults to 0.
    public var privatePensionByMember: [String: Int] = [:] {
        didSet {
            if let data = try? JSONEncoder().encode(privatePensionByMember) {
                UserDefaults.standard.set(data, forKey: Keys.privatePensionByMember)
            }
        }
    }

    /// Company-pension preset for a member (`.none` when unset).
    public func pensionPreset(forMemberID id: UUID?) -> CompanyPensionPreset {
        guard let id, let kind = pensionPresetByMember[id.uuidString] else { return .none }
        switch kind {
        case "itp1OrSafLo": return .itp1OrSafLo
        case "itp2": return .itp2
        case "kapKL": return .kapKL
        case "custom":
            return .custom(rate: pensionCustomRateByMember[id.uuidString] ?? 0)
        default: return .none
        }
    }

    /// Stores a company-pension preset for a member; a nil id stores
    /// nothing (pension settings are per person, no shared default).
    public func setPensionPreset(_ preset: CompanyPensionPreset, forMemberID id: UUID?) {
        guard let id else { return }
        switch preset {
        case .none: pensionPresetByMember[id.uuidString] = "none"
        case .itp1OrSafLo: pensionPresetByMember[id.uuidString] = "itp1OrSafLo"
        case .itp2: pensionPresetByMember[id.uuidString] = "itp2"
        case .kapKL: pensionPresetByMember[id.uuidString] = "kapKL"
        case .custom(let rate):
            pensionPresetByMember[id.uuidString] = "custom"
            pensionCustomRateByMember[id.uuidString] = rate
        }
    }

    /// Manual private-pension saving (kr/month) for a member; 0 when unset.
    public func privatePensionMonthly(forMemberID id: UUID?) -> Int {
        guard let id else { return 0 }
        return privatePensionByMember[id.uuidString] ?? 0
    }

    /// Stores a private-pension amount for a member; a nil id stores
    /// nothing.
    public func setPrivatePensionMonthly(_ value: Int, forMemberID id: UUID?) {
        guard let id else { return }
        privatePensionByMember[id.uuidString] = max(value, 0)
    }

    /// Hide the SGI full-time warning in FkassaView when part-time is enabled.
    ///
    /// The calculation is unchanged — only the explanatory warning text is hidden.
    ///
    /// - Note: The default is `false` (warning shown).
    public var hideSgiWarning: Bool = false {
        didSet { UserDefaults.standard.set(hideSgiWarning, forKey: Keys.hideSgiWarning) }
    }
    public var kommun: String = "" { didSet { UserDefaults.standard.set(kommun, forKey: Keys.kommun) } }
    public var kolumn: Int = 1 { didSet { UserDefaults.standard.set(kolumn, forKey: Keys.kolumn) } }
    /// In-memory revision that reruns tax refreshes after the cache is cleared.
    public var taxCacheRevision: Int = 0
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
        if let data = d.data(forKey: Keys.fullTimeSalaryByMember),
           let saved = try? JSONDecoder().decode([String: Int].self, from: data) {
            fullTimeSalaryByMember = saved
        }
        kyrka  = d.bool(forKey: Keys.kyrka)
        if let data = d.data(forKey: Keys.kyrkaByMember),
           let saved = try? JSONDecoder().decode([String: Bool].self, from: data) {
            kyrkaByMember = saved
        }
        fack   = d.bool(forKey: Keys.fack)
        if let data = d.data(forKey: Keys.fackByMember),
           let saved = try? JSONDecoder().decode([String: Bool].self, from: data) {
            fackByMember = saved
        }
        if let data = d.data(forKey: Keys.sgiFullTimeByMember),
           let saved = try? JSONDecoder().decode([String: Bool].self, from: data) {
            sgiFullTimeByMember = saved
        }
        if let data = d.data(forKey: Keys.pensionPresetByMember),
           let saved = try? JSONDecoder().decode([String: String].self, from: data) {
            pensionPresetByMember = saved
        }
        if let data = d.data(forKey: Keys.pensionCustomRateByMember),
           let saved = try? JSONDecoder().decode([String: Double].self, from: data) {
            pensionCustomRateByMember = saved
        }
        if let data = d.data(forKey: Keys.privatePensionByMember),
           let saved = try? JSONDecoder().decode([String: Int].self, from: data) {
            privatePensionByMember = saved
        }
        hideSgiWarning = d.bool(forKey: Keys.hideSgiWarning)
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
