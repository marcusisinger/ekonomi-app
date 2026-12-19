#if canImport(SwiftUI)
import SwiftUI
import EconomyKit
import Observation

/// Shared calculation settings across all tabs (Skatt / Lön / Föräldrapenning).
/// Values are persisted to UserDefaults using the same keys as the previous
/// @AppStorage values, so existing selections survive the migration.
@Observable
final class CalcSettings {
    private enum Keys {
        static let salary = "salary"
        static let kyrka  = "kyrka"
        static let fack   = "fack"
        static let kommun = "kommun"
        static let kolumn = "kolumn"
        static let year   = "year"
    }

    /// Månadslön (brutto), shared between the Lön-tab and the Föräldrapenning-tab.
    var salary: Int = 0 { didSet { UserDefaults.standard.set(salary, forKey: Keys.salary) } }
    var kyrka: Bool = false { didSet { UserDefaults.standard.set(kyrka, forKey: Keys.kyrka) } }
    var fack: Bool = false { didSet { UserDefaults.standard.set(fack, forKey: Keys.fack) } }
    var kommun: String = "" { didSet { UserDefaults.standard.set(kommun, forKey: Keys.kommun) } }
    var kolumn: Int = 1 { didSet { UserDefaults.standard.set(kolumn, forKey: Keys.kolumn) } }
    var år: Int = cur_year { didSet { UserDefaults.standard.set(år, forKey: Keys.year) } }

    init() {
        let d = UserDefaults.standard
        salary = d.object(forKey: Keys.salary) != nil ? d.integer(forKey: Keys.salary) : 0
        kyrka  = d.bool(forKey: Keys.kyrka)
        fack   = d.bool(forKey: Keys.fack)
        kommun = d.string(forKey: Keys.kommun) ?? ""
        kolumn = d.object(forKey: Keys.kolumn) != nil ? d.integer(forKey: Keys.kolumn) : 1
        år     = d.object(forKey: Keys.year)   != nil ? d.integer(forKey: Keys.year)   : cur_year
    }
}

#endif
