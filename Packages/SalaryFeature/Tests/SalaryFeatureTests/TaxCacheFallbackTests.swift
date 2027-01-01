import XCTest
import Foundation
import EconomyKit
@testable import SalaryFeature

#if canImport(SwiftUI)
final class TaxCacheFallbackTests: XCTestCase {
    private let municipality = "TESTKOMMUN"
    private let year = 2099
    private let tableNumber = 29
    private let pbbKey = "fkassa.pbb.2099"
    private let probeID = "cache-test"

    private var tableCacheKey: String {
        "skattekolumnCache.tabell.\(municipality)-1-\(year)"
    }

    private var rowCacheKey: String {
        "skattekolumnCache.kolumner.\(tableNumber)-\(year)"
    }

    override func setUp() {
        super.setUp()
        removeCacheKeys()
        ReferenceDataSharing.set(.declined)
    }

    override func tearDown() {
        removeCacheKeys()
        UserDefaults.standard.removeObject(forKey: ReferenceDataSharing.storageKey)
        super.tearDown()
    }

    private func removeCacheKeys() {
        let defaults = UserDefaults.standard
        let keys = defaults.dictionaryRepresentation().keys.filter {
            $0.hasPrefix("skattekolumnCache.") ||
            $0.hasPrefix("skattekolumnFallback.") ||
            $0.hasPrefix("apistatus.\(probeID).")
        }
        for key in keys {
            defaults.removeObject(forKey: key)
        }
        defaults.removeObject(forKey: pbbKey)
    }

    private func seedTaxCache() throws {
        let tableObject: [String: Any] = [
            "tabellnr": tableNumber,
            "sats": 32.5,
            "kommunal": 21.0,
            "landsting": 11.0,
            "begravning": 0.5
        ]
        let tableData = try JSONSerialization.data(withJSONObject: tableObject)
        UserDefaults.standard.set(tableData, forKey: tableCacheKey)

        let row = Skattekolumn(
            resultCount: 1, offset: 0, limit: 1, queryTime: 1,
            results: [
                KolumnResult(
                    kolumn2: "", kolumn3: "", kolumn4: "", kolumn5: "",
                    kolumn6: "", kolumn7: "", tabellnr: String(tableNumber),
                    antalDgr: "", inkomstTOM: "30000", år: String(year),
                    inkomstFrOM: "0", kolumn1: "3000"
                )
            ]
        )
        let rowData = try JSONEncoder().encode(row)
        UserDefaults.standard.set(rowData, forKey: rowCacheKey)
    }

    func testClearedTaxCacheUsesLastGoodDataWhenSharingIsDeclined() async throws {
        try seedTaxCache()

        XCTAssertEqual(Skatt.cachedTableCount(), 1)
        XCTAssertEqual(Skatt.clearCache(), 2)
        XCTAssertEqual(Skatt.cachedTableCount(), 0)
        XCTAssertNil(UserDefaults.standard.data(forKey: tableCacheKey))
        XCTAssertNil(UserDefaults.standard.data(forKey: rowCacheKey))
        XCTAssertEqual(Skatt.cachedTabell(kommun: municipality, kyrka: true, år: year)?.0, tableNumber)
        XCTAssertNotNil(Skatt.cachedKolumner(kommun: municipality, kyrka: true, år: year))

        let table = try await Skatt().getSkattetabell(kommun: municipality, kyrka: true, år: year)
        XCTAssertEqual(table.0, tableNumber)
        let tax = try await Skatt().getSkattFromKolumn(
            tabell: tableNumber, lön: 30_000, år: year, kolumn: 1
        )
        XCTAssertEqual(tax, 3_000)
    }

    func testParentalBenefitUsesCachedPriceBaseWhenSharingIsDeclined() async throws {
        UserDefaults.standard.set(59_200, forKey: pbbKey)

        let result = try await Fkassa().getUtbetalning(
            lön: 30_000, år: year, skattesats: 10
        )
        XCTAssertEqual(
            result,
            FkassaAPI.dagpenning(lön: 30_000, maxSgi: 592_000, skattesats: 10)
        )
    }

    func testApiProbeDoesNotReportReachableWithoutConsent() async {
        ApiStatus.record(probeID, ok: true)

        let reachable = await ApiStatus.probe(probeID, urlString: "https://example.com")

        XCTAssertFalse(reachable)
        XCTAssertFalse(ApiStatus.isOk(probeID))
    }
}
#endif
