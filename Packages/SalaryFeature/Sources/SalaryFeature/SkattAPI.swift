#if canImport(SwiftUI)
import SwiftUI
import EconomyKit
import Foundation

let cur_year: Int = Calendar(identifier: .gregorian).dateComponents([.year], from: .now).year!

// MARK: - Skattetabell
struct Skattetabell: Codable {
    let resultCount, offset, limit, queryTime: Int
    let results: [Result]
}

// MARK: - Result
struct Result: Codable {
    let kyrkoavgift, summaInklKyrkoavgift, församling, kommunalSkatt: String
    let församlingsKod, kommun, begravningsAvgift, landstingsSkatt, summaExklKyrkoavgift, år: String
    
    enum CodingKeys: String, CodingKey {
        case kyrkoavgift
        case summaInklKyrkoavgift = "summa, inkl. kyrkoavgift"
        case församling
        case kommunalSkatt = "kommunal-skatt"
        case församlingsKod = "församlings-kod"
        case kommun
        case begravningsAvgift = "begravnings-avgift"
        case landstingsSkatt = "landstings-skatt"
        case summaExklKyrkoavgift = "summa, exkl. kyrkoavgift"
        case år
    }
}

extension String {
    var urlEncoded: String? {
        let allowedCharacterSet = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "~-_.åäöÅÄÖ"))
        return self.addingPercentEncoding(withAllowedCharacters: allowedCharacterSet)
    }
}

public class Skatt: ObservableObject {
    public init() {}

    // MARK: - Disk cache (UserDefaults) so the Lön tab paints instantly

    private struct TabellCache: Codable {
        let tabellnr: Int
        let sats: Double
        let kommunal: Double
        let landsting: Double
        let begravning: Double
    }

    private static let taxCachePrefix = "skattekolumnCache."
    private static let taxCacheFallbackPrefix = "skattekolumnFallback."

    private static func fallbackCacheKey(for key: String) -> String {
        "\(taxCacheFallbackPrefix)\(key.dropFirst(taxCachePrefix.count))"
    }

    private static func tabellCacheKey(kommun: String, kyrka: Bool, år: Int) -> String {
        let municipality = kommun.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return "\(taxCachePrefix)tabell.\(municipality)-\(kyrka ? 1 : 0)-\(år)"
    }
    private static func kolumnerCacheKey(tabell: Int, år: Int) -> String {
        "\(taxCachePrefix)kolumner.\(tabell)-\(år)"
    }

    /// Number of active cached tax tables. Row entries are not counted as
    /// separate tables; fallback entries are deliberately excluded.
    public static func cachedTableCount() -> Int {
        UserDefaults.standard.dictionaryRepresentation().keys.filter {
            $0.hasPrefix("\(taxCachePrefix)tabell.")
        }.count
    }

    /// Remove every active cached tax-table and tax-row entry, leaving all
    /// other settings and household data intact. Keep the previous entries as
    /// a last-good fallback so a failed refresh cannot make salary or parental
    /// benefit calculations disappear. The return value counts all removed
    /// active entries, including row entries.
    @discardableResult
    public static func clearCache() -> Int {
        let defaults = UserDefaults.standard
        let keys = defaults.dictionaryRepresentation().keys.filter {
            $0.hasPrefix(taxCachePrefix)
        }
        for key in keys {
            if let value = defaults.object(forKey: key) {
                defaults.set(value, forKey: Self.fallbackCacheKey(for: key))
            }
            defaults.removeObject(forKey: key)
        }
        return keys.count
    }

    private func storeTabellCache(kommun: String, kyrka: Bool, år: Int, tabellnr: Int, sats: Double, kommunal: Double, landsting: Double, begravning: Double) {
        if let data = try? JSONEncoder().encode(TabellCache(tabellnr: tabellnr, sats: sats, kommunal: kommunal, landsting: landsting, begravning: begravning)) {
            UserDefaults.standard.set(data, forKey: Self.tabellCacheKey(kommun: kommun, kyrka: kyrka, år: år))
        }
    }

    private static func cachedRow(tabell: Int, år: Int, includeFallback: Bool) -> Skattekolumn? {
        let key = kolumnerCacheKey(tabell: tabell, år: år)
        let candidates = includeFallback ? [key, fallbackCacheKey(for: key)] : [key]
        for candidate in candidates {
            guard let data = UserDefaults.standard.data(forKey: candidate),
                  let row = try? JSONDecoder().decode(Skattekolumn.self, from: data) else {
                continue
            }
            do {
                try SalaryTax.validate(row)
                return row
            } catch {
                // Try the fallback when the active row is malformed.
            }
        }
        return nil
    }

    /// Synchronous cache lookup for the Lön tab's first paint. Invalid cached
    /// rows are not treated as usable tax data. The fallback is used only when
    /// the active cache has been cleared or is malformed.
    static func cachedKolumner(kommun: String, kyrka: Bool, år: Int) -> Skattekolumn? {
        guard !kommun.isEmpty,
              let tabell = Self.cachedTabell(kommun: kommun, kyrka: kyrka, år: år,
                                             includeFallback: true) else {
            return nil
        }
        return Self.cachedRow(tabell: tabell.0, år: år, includeFallback: true)
    }

    /// Cache for the Settings summary, so a failed refresh can retain it and
    /// explicitly mark it as possibly stale.
    public static func cachedTabell(kommun: String, kyrka: Bool, år: Int) -> (Int, Double, Double, Double, Double)? {
        Self.cachedTabell(kommun: kommun, kyrka: kyrka, år: år, includeFallback: true)
    }

    private static func cachedTabell(kommun: String, kyrka: Bool, år: Int, includeFallback: Bool) -> (Int, Double, Double, Double, Double)? {
        let municipality = kommun.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !municipality.isEmpty else { return nil }
        let key = tabellCacheKey(kommun: municipality, kyrka: kyrka, år: år)
        let candidates = includeFallback ? [key, fallbackCacheKey(for: key)] : [key]
        for candidate in candidates {
            guard let data = UserDefaults.standard.data(forKey: candidate),
                  let cached = try? JSONDecoder().decode(TabellCache.self, from: data),
                  cached.tabellnr > 0,
                  [cached.sats, cached.kommunal, cached.landsting, cached.begravning].allSatisfy({
                      $0.isFinite && $0 >= 0
                  }) else {
                continue
            }
            return (cached.tabellnr, cached.sats, cached.kommunal, cached.landsting, cached.begravning)
        }
        return nil
    }

    func getSkattekolumner(tabell: Int, år: Int) async throws -> Skattekolumn {
        guard tabell > 0, år > 0 else {
            ApiStatus.record(ApiStatus.skatteverket, ok: false)
            throw PublicAPIError.invalidResponse("Invalid tax-table request")
        }
        if let row = Self.cachedRow(tabell: tabell, år: år, includeFallback: false) {
            return row
        }
        guard let url = SalaryTax.url(tabell: tabell, år: år) else {
            ApiStatus.record(ApiStatus.skatteverket, ok: false)
            throw PublicAPIError.invalidResponse("Invalid tax-table request")
        }
        do {
            let row = try await PublicAPIClient.fetch(
                URLRequest(url: url), as: Skattekolumn.self, context: "tax columns"
            )
            try SalaryTax.validate(row)
            let cachedData = try JSONEncoder().encode(row)
            UserDefaults.standard.set(cachedData, forKey: Self.kolumnerCacheKey(tabell: tabell, år: år))
            ApiStatus.record(ApiStatus.skatteverket, ok: true)
            return row
        } catch {
            ApiStatus.record(ApiStatus.skatteverket, ok: false)
            if let row = Self.cachedRow(tabell: tabell, år: år, includeFallback: true) {
                return row
            }
            throw error
        }
    }

    func getSkatt(lön: Int, kolumn: Int, skattekolumner: Skattekolumn) throws -> Int {
        try SalaryTax.validatedAmount(salary: lön, kolumn: kolumn, in: skattekolumner)
    }
    
    func getSkattFromKolumn(tabell: Int, lön: Int, år: Int, kolumn: Int = 1) async throws -> Int {
        guard lön >= 0, (1...7).contains(kolumn), tabell > 0, år > 0 else {
            ApiStatus.record(ApiStatus.skatteverket, ok: false)
            throw PublicAPIError.invalidResponse("Invalid tax request")
        }
        if lön < SalaryTax.taxFreeThreshold { return 0 }
        do {
            let row = try await getSkattekolumner(tabell: tabell, år: år)
            return try SalaryTax.validatedAmount(salary: lön, kolumn: kolumn, in: row)
        } catch {
            ApiStatus.record(ApiStatus.skatteverket, ok: false)
            throw error
        }
    }
    
    public func getSkattetabell(kommun: String, kyrka: Bool = false, år: Int) async throws -> (Int, Double, Double, Double, Double) {
        let municipality = kommun.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !municipality.isEmpty, år > 0 else {
            ApiStatus.record(ApiStatus.skatteverket, ok: false)
            throw PublicAPIError.invalidResponse("Invalid tax-rate request")
        }
        if let cached = Self.cachedTabell(kommun: municipality, kyrka: kyrka, år: år,
                                          includeFallback: false) {
            return cached
        }
        var components = URLComponents(string:
            "https://skatteverket.entryscape.net/rowstore/dataset/c67b320b-ffee-4876-b073-dd9236cd2a99"
        )
        components?.queryItems = [
            URLQueryItem(name: "kommun", value: municipality),
            URLQueryItem(name: "år", value: String(år)),
            URLQueryItem(name: "_limit", value: "100"),
            URLQueryItem(name: "_offset", value: "0")
        ]
        guard let url = components?.url else {
            ApiStatus.record(ApiStatus.skatteverket, ok: false)
            throw PublicAPIError.invalidResponse("Invalid tax-rate request")
        }
        do {
            let table = try await PublicAPIClient.fetch(
                URLRequest(url: url), as: Skattetabell.self, context: "municipality tax rates"
            )
            guard let row = table.results.first,
                  let withChurch = Double(row.summaInklKyrkoavgift),
                  let withoutChurch = Double(row.summaExklKyrkoavgift),
                  let municipal = Double(row.kommunalSkatt),
                  let regional = Double(row.landstingsSkatt),
                  let burial = Double(row.begravningsAvgift) else {
                throw PublicAPIError.invalidResponse("Missing municipality tax rates")
            }
            let rates = [withChurch, withoutChurch, municipal, regional, burial]
            guard rates.allSatisfy({ $0.isFinite && $0 >= 0 }),
                  Int(round(kyrka ? withChurch : withoutChurch)) > 0 else {
                throw PublicAPIError.invalidResponse("Invalid municipality tax rates")
            }

            // Församling spelar ingen roll så ta första bästa.
            let tableNumber = Int(round(kyrka ? withChurch : withoutChurch))
            storeTabellCache(kommun: municipality, kyrka: kyrka, år: år,
                            tabellnr: tableNumber, sats: withChurch,
                            kommunal: municipal, landsting: regional, begravning: burial)
            ApiStatus.record(ApiStatus.skatteverket, ok: true)
            return (tableNumber, withChurch, municipal, regional, burial)
        } catch {
            ApiStatus.record(ApiStatus.skatteverket, ok: false)
            if let cached = Self.cachedTabell(kommun: municipality, kyrka: kyrka, år: år,
                                              includeFallback: true) {
                return cached
            }
            throw error
        }
    }
}

#endif
