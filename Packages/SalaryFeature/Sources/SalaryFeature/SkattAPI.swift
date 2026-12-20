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

// MARK: - SkattekolumnRow
struct SkattekolumnRow: Codable {
    let next: String
    let resultCount, offset, limit, queryTime: Int
    let results: [KolumnResultRow]
}

// MARK: - Result
struct KolumnResultRow: Codable {
    let kolumn2, kolumn3, kolumn4, kolumn5: String
    let kolumn6, kolumn7, tabellnr, antalDgr: String
    let inkomstTOM, år, inkomstFrOM, kolumn1: String
    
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

    private static func tabellCacheKey(kommun: String, kyrka: Bool, år: Int) -> String {
        "skattekolumnCache.tabell.\(kommun.uppercased())-\(kyrka ? 1 : 0)-\(år)"
    }
    private static func kolumnerCacheKey(tabell: Int, år: Int) -> String {
        "skattekolumnCache.kolumner.\(tabell)-\(år)"
    }

    private func storeTabellCache(kommun: String, kyrka: Bool, år: Int, tabellnr: Int, sats: Double, kommunal: Double, landsting: Double, begravning: Double) {
        if let data = try? JSONEncoder().encode(TabellCache(tabellnr: tabellnr, sats: sats, kommunal: kommunal, landsting: landsting, begravning: begravning)) {
            UserDefaults.standard.set(data, forKey: Self.tabellCacheKey(kommun: kommun, kyrka: kyrka, år: år))
        }
    }

    /// Synchronous cache lookup for the Lön tab's first paint: returns the last
    /// fetched columns for this kommun/kyrka/year, or nil if never fetched.
    public static func cachedKolumner(kommun: String, kyrka: Bool, år: Int) -> SkattekolumnRow? {
        guard !kommun.isEmpty,
              let tabellData = UserDefaults.standard.data(forKey: tabellCacheKey(kommun: kommun, kyrka: kyrka, år: år)),
              let tabell = try? JSONDecoder().decode(TabellCache.self, from: tabellData),
              tabell.tabellnr > 0,
              let kolData = UserDefaults.standard.data(forKey: kolumnerCacheKey(tabell: tabell.tabellnr, år: år)) else {
            return nil
        }
        return try? JSONDecoder().decode(SkattekolumnRow.self, from: kolData)
    }

    func getSkattekolumner(tabell: Int, år: Int) async throws -> SkattekolumnRow {    
        let originalString = """
https://skatteverket.entryscape.net/rowstore/dataset/88320397-5c32-4c16-ae79-d36d95b17b95?tabellnr=\(tabell)&%C3%A5r=\(år)&_limit=500&_offset=36
"""
        let encodedString = originalString.addingPercentEncoding(withAllowedCharacters: CharacterSet(charactersIn: "!*'();@+$,#[]{} ").inverted)
        
        print(encodedString!)
        
        guard let url = URL(string: encodedString!) else { fatalError("Missing URL") }
        
        let (data, response) = try await URLSession.shared.data(from: url)
        
        guard let httpResponse = response as? HTTPURLResponse,
              httpResponse.statusCode == 200 else {
            print("network error 1")
            ApiStatus.record(ApiStatus.skatteverket, ok: false)
            return SkattekolumnRow(next: "", resultCount: 0, offset: 0, limit: 0, queryTime: 0, results: [KolumnResultRow(kolumn2: "", kolumn3: "", kolumn4: "", kolumn5: "", kolumn6: "", kolumn7: "", tabellnr: "", antalDgr: "", inkomstTOM: "", år: "", inkomstFrOM: "", kolumn1: "")])
        }
        
        let skattekolumner = try JSONDecoder().decode(SkattekolumnRow.self, from: data)
        ApiStatus.record(ApiStatus.skatteverket, ok: true)
        UserDefaults.standard.set(data, forKey: Self.kolumnerCacheKey(tabell: tabell, år: år))

        return skattekolumner
    }
    
    func getSkatt(lön: Int, kolumn: Int, skattekolumner: SkattekolumnRow) -> Int {
        // Hitta närmaste fr.o.m lön i 
        var index = 0
        for i in 0..<skattekolumner.limit
        {
            let col = skattekolumner.results[i]
            let from = Int(col.inkomstFrOM)!
            if (from > lön){ break }
            index = i
        }
        if (index == skattekolumner.limit)
        {
            index -= 1
        }
        
        var skatt: Int
        switch kolumn {
        case 1:
            skatt = Int(round(Float(skattekolumner.results[index].kolumn1)!))
        case 2:
            skatt = Int(round(Float(skattekolumner.results[index].kolumn2)!))
        case 3:
            skatt = Int(round(Float(skattekolumner.results[index].kolumn3)!))
        case 4:
            skatt = Int(round(Float(skattekolumner.results[index].kolumn4)!))
        case 5:
            skatt = Int(round(Float(skattekolumner.results[index].kolumn5)!))
        case 6:
            skatt = Int(round(Float(skattekolumner.results[index].kolumn6)!))
        default:
            skatt = 0
        }
        
        if (skatt > 0 && skatt < 100)
        {
            return Int(round(Double(skatt) / 100.0 * Double(lön)))
        }
        
        return skatt
    }
    
    func getSkattFromKolumn(tabell: Int, lön: Int, år: Int, kolumn: Int = 1) async throws -> Int {    
        
        if (lön < 2000)
            {
            return 0
        }
        
        let originalString = """
https://skatteverket.entryscape.net/rowstore/dataset/88320397-5c32-4c16-ae79-d36d95b17b95?tabellnr=\(tabell)&%C3%A5r=\(år)&_limit=500&_offset=36
"""
        let encodedString = originalString.addingPercentEncoding(withAllowedCharacters: CharacterSet(charactersIn: "!*'();@+$,#[]{} ").inverted)
        
        print(encodedString!)
        
        guard let url = URL(string: encodedString!) else { fatalError("Missing URL") }
        
        let (data, response) = try await URLSession.shared.data(from: url)
        
        guard let httpResponse = response as? HTTPURLResponse,
              httpResponse.statusCode == 200 else {
            print("network error 1")
            return 0
        }
        
        let skattekolumner = try JSONDecoder().decode(SkattekolumnRow.self, from: data)
        // över 80000kr så beräknas det i % istället
        
        // Hitta närmaste fr.o.m lön i 
        var index = 0
        for i in 0..<skattekolumner.limit
        {
            let col = skattekolumner.results[i]
            let from = Int(col.inkomstFrOM)!
            if (from > lön){ break }
            index = i
        }
        if (index == skattekolumner.limit)
            {
            index -= 1
        }
        
        var skatt: Int
        switch kolumn {
        case 1:
            skatt = Int(round(Float(skattekolumner.results[index].kolumn1)!))
        case 2:
            skatt = Int(round(Float(skattekolumner.results[index].kolumn2)!))
        case 3:
            skatt = Int(round(Float(skattekolumner.results[index].kolumn3)!))
        case 4:
            skatt = Int(round(Float(skattekolumner.results[index].kolumn4)!))
        case 5:
            skatt = Int(round(Float(skattekolumner.results[index].kolumn5)!))
        case 6:
            skatt = Int(round(Float(skattekolumner.results[index].kolumn6)!))
        default:
            skatt = 0
        }
        
        if (skatt > 0 && skatt < 100)
        {
            return Int(round(Double(skatt) / 100.0 * Double(lön)))
        }
    
        return skatt
    }
    
    public func getSkattetabell(kommun: String, kyrka: Bool = false, år: Int) async throws -> (Int, Double, Double, Double, Double) {
        let originalString = """
https://skatteverket.entryscape.net/rowstore/dataset/c67b320b-ffee-4876-b073-dd9236cd2a99?kommun=\(kommun.uppercased())&år=\(år)&_limit=100&_offset=0
"""
        let encodedString = originalString.addingPercentEncoding(withAllowedCharacters: CharacterSet(charactersIn: "!*'();@+$,%#[]{} ").inverted)
        
        print(encodedString!)

        guard let url = URL(string: encodedString!) else { fatalError("Missing URL") }
        let (data, response) = try await URLSession.shared.data(from: url)
        
        guard let httpResponse = response as? HTTPURLResponse,
              httpResponse.statusCode == 200 else {
               print("network error")
            print(response)
            ApiStatus.record(ApiStatus.skatteverket, ok: false)
            return (0, 0.0, 0.0, 0.0, 0.0)
        }
        
        let skattetabell = try JSONDecoder().decode(Skattetabell.self, from: data)
        ApiStatus.record(ApiStatus.skatteverket, ok: true)
        
        // Församling spelar ingen roll så ta första bästa
        let skattesats = Double(Float(skattetabell.results.first!.summaInklKyrkoavgift)!)
        let kommunal = Double(Float(skattetabell.results.first!.kommunalSkatt)!)
        let landsting = Double(Float(skattetabell.results.first!.landstingsSkatt)!)
        let begravning = Double(Float(skattetabell.results.first!.begravningsAvgift)!)

        let tabellnr = Int(round(Float(kyrka ? skattetabell.results.first!.summaInklKyrkoavgift : skattetabell.results.first!.summaExklKyrkoavgift)!))
        storeTabellCache(kommun: kommun, kyrka: kyrka, år: år, tabellnr: tabellnr, sats: skattesats, kommunal: kommunal, landsting: landsting, begravning: begravning)
        return (tabellnr, skattesats, kommunal, landsting, begravning)
    }
}

#endif
