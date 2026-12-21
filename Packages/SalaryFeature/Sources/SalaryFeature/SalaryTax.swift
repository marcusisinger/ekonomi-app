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

    /// Tax in SEK for a monthly salary, using one column (1...7) of a tax table.
    /// Table values are either absolute SEK amounts or percentages (< 100).
    public static func amount(salary: Int, kolumn: Int, in table: Skattekolumn) -> Int {
        if salary < taxFreeThreshold { return 0 }
        guard !table.results.isEmpty else { return 0 }

        // Find the last row whose "inkomst fr.o.m." is <= salary.
        var index = 0
        for i in 0..<min(table.limit, table.results.count) {
            guard let from = Int(table.results[i].inkomstFrOM) else { continue }
            if from > salary { break }
            index = i
        }

        let raw: String
        switch kolumn {
        case 1: raw = table.results[index].kolumn1
        case 2: raw = table.results[index].kolumn2
        case 3: raw = table.results[index].kolumn3
        case 4: raw = table.results[index].kolumn4
        case 5: raw = table.results[index].kolumn5
        case 6: raw = table.results[index].kolumn6
        case 7: raw = table.results[index].kolumn7
        default: return 0
        }

        guard let value = Float(raw) else { return 0 }
        let skatt = Int(round(value))

        // Percentages in the tables are stored as plain numbers (e.g. 25 = 25 %).
        if skatt > 0 && skatt < 100 {
            return Int(round(Double(skatt) / 100.0 * Double(salary)))
        }
        return skatt
    }
}