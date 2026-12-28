import Foundation

// Pure calculation core for Swedish salary tax (skatt), ported from fkassa-app.
// No SwiftUI / no network here — see SkattService.swift for fetching tables.

// MARK: - Skattetabeller (Skatteverket rowstore datasets)

public struct Skattekolumn: Codable, Sendable {
    public let resultCount, offset, limit, queryTime: Int
    public let results: [KolumnResult]

    public init(resultCount: Int, offset: Int, limit: Int, queryTime: Int, results: [KolumnResult]) {
        self.resultCount = resultCount
        self.offset = offset
        self.limit = limit
        self.queryTime = queryTime
        self.results = results
    }
}

public struct KolumnResult: Codable, Sendable {
    public let kolumn2, kolumn3, kolumn4, kolumn5: String
    public let kolumn6, kolumn7, tabellnr, antalDgr: String
    public let inkomstTOM, år, inkomstFrOM, kolumn1: String

    enum CodingKeys: String, CodingKey {
        case kolumn2 = "kolumn 2"
        case kolumn3 = "kolumn 3"
        case kolumn4 = "kolumn 4"
        case kolumn5 = "kolumn 5"
        case kolumn6 = "kolumn 6"
        case kolumn7 = "kolumn 7"
        case tabellnr
        case antalDgr = "antal dgr"
        case inkomstTOM = "inkomst t.o.m."
        case år
        case inkomstFrOM = "inkomst fr.o.m."
        case kolumn1 = "kolumn 1"
    }

    public init(kolumn2: String, kolumn3: String, kolumn4: String, kolumn5: String,
                kolumn6: String, kolumn7: String, tabellnr: String, antalDgr: String,
                inkomstTOM: String, år: String, inkomstFrOM: String, kolumn1: String) {
        self.kolumn2 = kolumn2
        self.kolumn3 = kolumn3
        self.kolumn4 = kolumn4
        self.kolumn5 = kolumn5
        self.kolumn6 = kolumn6
        self.kolumn7 = kolumn7
        self.tabellnr = tabellnr
        self.antalDgr = antalDgr
        self.inkomstTOM = inkomstTOM
        self.år = år
        self.inkomstFrOM = inkomstFrOM
        self.kolumn1 = kolumn1
    }
}

// MARK: - Tax lookup (pure)

public enum SalaryTax {
    /// Salaries below this are tax-free in the tables.
    public static let taxFreeThreshold = 2000

    /// Build the Skatteverket rowstore URL for a tax table and year.
    public static func url(tabell: Int, år: Int) -> URL? {
        let originalString = """
        https://skatteverket.entryscape.net/rowstore/dataset/88320397-5c32-4c16-ae79-d36d95b17b95?tabellnr=\(tabell)&%C3%A5r=\(år)&_limit=500&_offset=36
        """
        let encodedString = originalString.addingPercentEncoding(
            withAllowedCharacters: CharacterSet(charactersIn: "!*'();@+$,#[]{} ").inverted)
        guard let encodedString else { return nil }
        return URL(string: encodedString)
    }

    /// Reject malformed rows before they can be cached or used for a calculation.
    public static func validate(_ table: Skattekolumn) throws {
        guard !table.results.isEmpty else {
            throw PublicAPIError.invalidResponse("Tax table has no rows")
        }
        for row in table.results {
            guard let from = Int(row.inkomstFrOM), from >= 0,
                  let tableNumber = Int(row.tabellnr), tableNumber > 0 else {
                throw PublicAPIError.invalidResponse("Invalid tax-table row")
            }
            for raw in [row.kolumn1, row.kolumn2, row.kolumn3, row.kolumn4,
                        row.kolumn5, row.kolumn6, row.kolumn7] {
                // Skatteverket uses an empty string for unused tax columns.
                // validate() must accept that; validatedAmount() still rejects
                // an empty value when the selected column is actually used.
                if raw.isEmpty { continue }
                guard let value = Double(raw), value.isFinite, value >= 0,
                      value <= Double(Int.max) else {
                    throw PublicAPIError.invalidResponse("Invalid tax value")
                }
            }
        }
    }

    /// Validating calculation used by network code. Unlike `amount`, malformed
    /// input throws instead of silently becoming a plausible zero tax value.
    public static func validatedAmount(salary: Int, kolumn: Int, in table: Skattekolumn) throws -> Int {
        guard salary >= 0, (1...7).contains(kolumn) else {
            throw PublicAPIError.invalidResponse("Invalid salary or tax column")
        }
        if salary < taxFreeThreshold { return 0 }
        try validate(table)

        // Select the greatest eligible lower bound; do not assume row order or
        // trust `limit` as the number of decoded rows.
        var selected: KolumnResult?
        var selectedFrom = -1
        for row in table.results {
            guard let from = Int(row.inkomstFrOM) else {
                throw PublicAPIError.invalidResponse("Invalid tax-table row")
            }
            if from <= salary && from > selectedFrom {
                selected = row
                selectedFrom = from
            }
        }
        guard let row = selected else {
            throw PublicAPIError.invalidResponse("No tax row for salary")
        }

        let raw: String
        switch kolumn {
        case 1: raw = row.kolumn1
        case 2: raw = row.kolumn2
        case 3: raw = row.kolumn3
        case 4: raw = row.kolumn4
        case 5: raw = row.kolumn5
        case 6: raw = row.kolumn6
        case 7: raw = row.kolumn7
        default: throw PublicAPIError.invalidResponse("Invalid tax column")
        }
        guard let value = Double(raw) else {
            throw PublicAPIError.invalidResponse("Invalid tax value")
        }
        if value > 0 && value < 100 {
            let percentTax = value / 100.0 * Double(salary)
            guard percentTax <= Double(Int.max) else {
                throw PublicAPIError.invalidResponse("Tax value is too large")
            }
            return Int(round(percentTax))
        }
        return Int(round(value))
    }

    /// Safe UI wrapper. Network/cached tables are validated before use; malformed
    /// direct input still returns zero rather than crashing the view.
    public static func amount(salary: Int, kolumn: Int, in table: Skattekolumn) -> Int {
        (try? validatedAmount(salary: salary, kolumn: kolumn, in: table)) ?? 0
    }
}