import XCTest
@testable import SalaryFeature

final class SalaryTaxTests: XCTestCase {
    /// Two-row fixture: row 0 = 25 % up to 39 999 kr, row 1 = 1 200 kr above.
    func makeTable() throws -> Skattekolumn {
        let json = """
        {"resultCount":2,"offset":36,"limit":2,"queryTime":10,"results":[
          {"kolumn 1":"25","kolumn 2":"30","kolumn 3":"0","kolumn 4":"0","kolumn 5":"0","kolumn 6":"0","kolumn 7":"",
           "inkomst fr.o.m.":"0","inkomst t.o.m.":"39999","tabellnr":"52","antal dgr":"365","år":"2024"},
          {"kolumn 1":"1200","kolumn 2":"0","kolumn 3":"0","kolumn 4":"0","kolumn 5":"0","kolumn 6":"0","kolumn 7":"",
           "inkomst fr.o.m.":"40000","inkomst t.o.m.":"9999999","tabellnr":"52","antal dgr":"365","år":"2024"}
        ]}
        """
        return try JSONDecoder().decode(Skattekolumn.self, from: Data(json.utf8))
    }

    func testTaxFreeBelowThreshold() throws {
        let table = try makeTable()
        XCTAssertEqual(SalaryTax.amount(salary: 1999, kolumn: 1, in: table), 0)
        // 2 000 kr at 25 % = 500 kr
        XCTAssertEqual(SalaryTax.amount(salary: 2000, kolumn: 1, in: table), 500)
    }

    func testPercentRow() throws {
        let table = try makeTable()
        XCTAssertEqual(SalaryTax.amount(salary: 30000, kolumn: 1, in: table), 7500)
    }

    func testKronorRow() throws {
        let table = try makeTable()
        XCTAssertEqual(SalaryTax.amount(salary: 45000, kolumn: 1, in: table), 1200)
    }

    func testEmptyUnusedColumnIsAccepted() throws {
        let table = try makeTable()
        XCTAssertNoThrow(try SalaryTax.validate(table))
        XCTAssertEqual(try SalaryTax.validatedAmount(salary: 30000, kolumn: 1, in: table), 7500)
    }

    func testEmptySelectedColumnThrows() throws {
        let table = try makeTable()
        let row = table.results[0]
        let invalidRow = KolumnResult(
            kolumn2: row.kolumn2, kolumn3: row.kolumn3, kolumn4: row.kolumn4,
            kolumn5: row.kolumn5, kolumn6: row.kolumn6, kolumn7: row.kolumn7,
            tabellnr: row.tabellnr, antalDgr: row.antalDgr,
            inkomstTOM: row.inkomstTOM, år: row.år,
            inkomstFrOM: row.inkomstFrOM, kolumn1: ""
        )
        let invalid = Skattekolumn(
            resultCount: 1, offset: 36, limit: 1, queryTime: 10,
            results: [invalidRow]
        )
        XCTAssertThrowsError(try SalaryTax.validatedAmount(salary: 30000, kolumn: 1, in: invalid))
    }

    func testRowBoundary() throws {
        let table = try makeTable()
        // 39 999 * 25 % = 9 999.75 -> rounds to 10 000
        XCTAssertEqual(SalaryTax.amount(salary: 39999, kolumn: 1, in: table), 10000)
        // 40 000 falls into the second row (fr.o.m. 40000)
        XCTAssertEqual(SalaryTax.amount(salary: 40000, kolumn: 1, in: table), 1200)
    }

    func testUnknownColumnReturnsZero() throws {
        let table = try makeTable()
        XCTAssertEqual(SalaryTax.amount(salary: 30000, kolumn: 9, in: table), 0)
    }

    func testEmptyTableReturnsZero() {
        let empty = Skattekolumn(resultCount: 0, offset: 0, limit: 0, queryTime: 0, results: [])
        XCTAssertEqual(SalaryTax.amount(salary: 30000, kolumn: 1, in: empty), 0)
    }

    func testMalformedTableThrows() throws {
        let empty = Skattekolumn(resultCount: 0, offset: 0, limit: 0, queryTime: 0, results: [])
        XCTAssertThrowsError(try SalaryTax.validate(empty))
        XCTAssertThrowsError(try SalaryTax.validatedAmount(salary: 30000, kolumn: 1, in: empty))
    }

    func testLimitCannotCauseOutOfRangeAccess() throws {
        let table = try makeTable()
        let shortened = Skattekolumn(
            resultCount: 2, offset: 36, limit: 99, queryTime: 10,
            results: [table.results[0]]
        )
        XCTAssertEqual(SalaryTax.amount(salary: 30000, kolumn: 1, in: shortened), 7500)
    }

    func testInvalidNumericValueThrows() throws {
        let json = """
        {"resultCount":1,"offset":36,"limit":1,"queryTime":10,"results":[
          {"kolumn 1":"bad","kolumn 2":"0","kolumn 3":"0","kolumn 4":"0","kolumn 5":"0","kolumn 6":"0","kolumn 7":"0",
           "inkomst fr.o.m.":"0","inkomst t.o.m.":"39999","tabellnr":"52","antal dgr":"365","år":"2024"}
        ]}
        """
        let table = try JSONDecoder().decode(Skattekolumn.self, from: Data(json.utf8))
        XCTAssertThrowsError(try SalaryTax.validate(table))
        XCTAssertThrowsError(try SalaryTax.validatedAmount(salary: 30000, kolumn: 1, in: table))
    }

    func testMalformedJSONThrows() {
        XCTAssertThrowsError(try PublicAPIClient.decode(Data("{bad".utf8), as: Skattekolumn.self, context: "tax table"))
    }

    func testURLCarriesTableAndYear() throws {
        let url = try XCTUnwrap(SalaryTax.url(tabell: 52, år: 2024))
        XCTAssertTrue(url.absoluteString.contains("tabellnr=52"))
        XCTAssertTrue(url.absoluteString.contains("%C3%A5r=2024"))
    }
}