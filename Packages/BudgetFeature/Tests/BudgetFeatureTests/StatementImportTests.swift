import XCTest
@testable import BudgetFeature

final class StatementImportTests: XCTestCase {

    private func fixture(_ name: String) throws -> Data {
        // Load from disk relative to this file so the tests run under both
        // SwiftPM (Bundle.module) and a plain Xcode test target.
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("Fixtures/\(name).csv")
        guard FileManager.default.fileExists(atPath: url.path) else {
            XCTFail("missing fixture \(name)"); throw StatementParseError.empty
        }
        return try Data(contentsOf: url)
    }

    func testParseNordeaOneYear() throws {
        let tx = try StatementImport.parse(try fixture("nordea-one-year"))
        XCTAssertEqual(tx.count, 72)
        let rent = tx.filter { $0.payee == "HYRESVÄRDEN AB" }
        XCTAssertEqual(rent.count, 12)
        XCTAssertTrue(rent.allSatisfy { $0.amount == -8500 })
        XCTAssertEqual(rent.first?.bankCategory, "Hyra")
        XCTAssertEqual(tx.first { $0.payee == "ELBOLAGET" }?.amount, -1890) // -1890,40 rounds to -1890
    }

    func testParseGenericComma() throws {
        let tx = try StatementImport.parse(try fixture("generic-comma"))
        XCTAssertEqual(tx.count, 15)
        XCTAssertEqual(tx.first?.amount, -8500)
        XCTAssertEqual(tx.first?.bankCategory, nil)
    }

    func testParseAmountVariants() {
        XCTAssertEqual(StatementImport.parseAmount("1 234,56"), 1235)
        XCTAssertEqual(StatementImport.parseAmount("-57,00"), -57)
        XCTAssertEqual(StatementImport.parseAmount("42500.00"), 42500)
        XCTAssertEqual(StatementImport.parseAmount("12,345.67"), 12346)
        XCTAssertEqual(StatementImport.parseAmount("12.345,67"), 12346)
        XCTAssertNil(StatementImport.parseAmount("abc"))
    }

    func testParseDateVariants() {
        XCTAssertNotNil(StatementImport.parseDate("2024-03-01"))
        XCTAssertNotNil(StatementImport.parseDate("01/03/2024"))
        XCTAssertNotNil(StatementImport.parseDate("01-03-2024"))
        XCTAssertNil(StatementImport.parseDate("not a date"))
    }

    func testWindows1252Decoding() {
        // "HYRESVÄRDEN" in Windows-1252: Ä = 0xC4
        var data = Data("2024-01-01;Hyra;Text;".utf8)
        data.append(contentsOf: [0x48, 0x59, 0x52, 0x45, 0x53, 0x56, 0xC4, 0x52, 0x44, 0x45, 0x4E])
        data.append(Data(";8500,00".utf8))
        let decoded = StatementImport.decode(data)
        XCTAssertTrue(decoded?.contains("HYRESVÄRDEN") ?? false)
    }

    func testRecurringFromYearFixture() throws {
        let tx = try StatementImport.parse(try fixture("nordea-one-year"))
        let suggestions = StatementImport.detectRecurring(in: tx)
        let rent = try XCTUnwrap(suggestions.first { $0.payeeKey == "HYRESVARDEN AB" })
        XCTAssertEqual(rent.amount, -8500)
        XCTAssertEqual(rent.occurrences, 12)
        XCTAssertEqual(rent.confidence, .high)
        XCTAssertFalse(rent.isIncome)
        XCTAssertEqual(rent.bankCategory, "Hyra")

        let salary = try XCTUnwrap(suggestions.first { $0.payeeKey == "ACME AB" })
        XCTAssertTrue(salary.isIncome)
        XCTAssertEqual(salary.amount, 42500)

        // Electricity varies a lot month to month: still detected, medium confidence.
        let electricity = try XCTUnwrap(suggestions.first { $0.payeeKey == "ELBOLAGET" })
        XCTAssertEqual(electricity.occurrences, 12)
        XCTAssertEqual(electricity.confidence, .medium)

        // One-off rows never appear in a multi-month statement.
        XCTAssertFalse(suggestions.contains { $0.payeeKey == "ICA MAXI" })
    }

    func testSingleMonthStatementGroupsPayees() throws {
        let tx = try StatementImport.parse(try fixture("nordea-one-month"))
        let suggestions = StatementImport.detectRecurring(in: tx)
        XCTAssertTrue(suggestions.allSatisfy(\.singleOccurrence))
        XCTAssertTrue(suggestions.contains { $0.payeeKey == "HYRESVARDEN AB" && $0.amount == -8500 })
        XCTAssertTrue(suggestions.contains { $0.payeeKey == "ICA MAXI" && $0.occurrences == 2 })
    }

    func testOneOffInMultiMonthStatementIgnored() throws {
        let text = """
        Datum;Kategori;Text;Belopp
        2024-01-05;Mat;ICA MAXI;-1000,00
        2024-02-01;Hyra;HYRESVÄRDEN AB;-8500,00
        2024-03-01;Hyra;HYRESVÄRDEN AB;-8500,00
        """
        let suggestions = StatementImport.detectRecurring(in: try StatementImport.parse(text))
        XCTAssertEqual(suggestions.map(\.payeeKey), ["HYRESVARDEN AB"])
    }

    func testMissingColumnsThrows() {
        XCTAssertThrowsError(try StatementImport.parse("foo;bar\n1;2")) {
            XCTAssertEqual($0 as? StatementParseError, .missingColumns)
        }
    }
}
