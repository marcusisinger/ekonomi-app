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

    func testParseAmountThousandsWithOneSeparator() {
        XCTAssertEqual(StatementImport.parseAmount("12,345"), 12_345)
        XCTAssertEqual(StatementImport.parseAmount("12.345"), 12_345)
        XCTAssertEqual(StatementImport.parseAmount("1,234,567"), 1_234_567)
        XCTAssertEqual(StatementImport.parseAmount("1.234.567"), 1_234_567)
        XCTAssertEqual(StatementImport.parseAmount("12,345,67"), 12_346)
        XCTAssertEqual(StatementImport.parseAmount("12.345.67"), 12_346)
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

    // MARK: - Generic CSV shapes

    func testParseTabDebitCredit() throws {
        let tx = try StatementImport.parse(try fixture("tab-debit-credit"))
        XCTAssertEqual(tx.count, 10)
        XCTAssertEqual(tx.first { $0.payee == "Hyresvarden AB" }?.amount, -8500)
        XCTAssertEqual(tx.first { $0.payee == "ACME AB" }?.amount, 42500)
        XCTAssertEqual(tx.first { $0.payee == "Elbolaget" }?.amount, -1890)
        XCTAssertEqual(tx.first { $0.payee == "ICA STOR" }?.amount, -343) // -342.50 rounds to -343
    }

    func testParsePipeParenthesesAndMonthNameDates() throws {
        let tx = try StatementImport.parse(try fixture("pipe-parens"))
        XCTAssertEqual(tx.count, 9)
        XCTAssertTrue(tx.filter { $0.payee == "Hyresvarden AB" }.allSatisfy { $0.amount == -8500 })
        XCTAssertTrue(tx.filter { $0.payee == "ACME AB" }.allSatisfy { $0.amount == 42500 })
    }

    func testParseNoCategoryColumn() throws {
        let tx = try StatementImport.parse(try fixture("no-category"))
        XCTAssertEqual(tx.count, 9)
        XCTAssertTrue(tx.allSatisfy { $0.bankCategory == nil })
        XCTAssertEqual(tx.first { $0.payee == "HYRESVARDEN AB" }?.amount, -8500)
    }

    func testParseTitleRowsBeforeHeader() throws {
        let tx = try StatementImport.parse(try fixture("title-row"))
        XCTAssertEqual(tx.count, 9)
        XCTAssertEqual(tx.first?.bankCategory, "Hyra")
        XCTAssertEqual(tx.first?.amount, -8500) // unsigned, inferred from Saldo delta
    }

    func testAmountVariantsExtended() {
        XCTAssertEqual(StatementImport.parseAmount("(8500,00)"), -8500)
        XCTAssertEqual(StatementImport.parseAmount("8500,00-"), -8500)
        XCTAssertEqual(StatementImport.parseAmount("42 500,00 kr"), 42500)
        XCTAssertEqual(StatementImport.parseAmount("$1,234.56"), 1235)
        XCTAssertEqual(StatementImport.parseDate("1 Jan 2024"), StatementImport.parseDate("2024-01-01"))
        XCTAssertEqual(StatementImport.parseDate("20240101"), StatementImport.parseDate("2024-01-01"))
        XCTAssertEqual(StatementImport.parseDate("01.03.2024"), StatementImport.parseDate("2024-03-01"))
    }

    // MARK: - Amount / day-of-month fallback (no category, generic payee)

    func testGenericPayeeDetectedByAmountAndDayOfMonth() throws {
        let tx = try StatementImport.parse(try fixture("generic-payee"))
        XCTAssertEqual(tx.count, 12)
        let suggestions = StatementImport.detectRecurring(in: tx)
        // All rows share one payee, so payee grouping finds nothing;
        // the amount + day-of-month pass should find the three bills.
        XCTAssertEqual(suggestions.count, 3)
        XCTAssertTrue(suggestions.contains { $0.amount == -8500 && $0.occurrences == 3 })
        XCTAssertTrue(suggestions.contains { $0.amount == -1890 && $0.occurrences == 3 })
        XCTAssertTrue(suggestions.contains { $0.amount == -499 && $0.occurrences == 3 })
        XCTAssertTrue(suggestions.allSatisfy { $0.singleOccurrence == false })
    }

    func testNoCategoryPayeeGroupingStillWorks() throws {
        let tx = try StatementImport.parse(try fixture("no-category"))
        let suggestions = StatementImport.detectRecurring(in: tx)
        XCTAssertEqual(suggestions.count, 3)
        XCTAssertTrue(suggestions.contains { $0.payeeKey == "HYRESVARDEN AB" && $0.amount == -8500 })
    }

    // MARK: - Merging duplicate spellings

    private func monthlyTx(_ payee: String, amount: Int, day: Int, months: [Int] = [1, 2, 3, 4]) -> [StatementTransaction] {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return months.map {
            StatementTransaction(date: cal.date(from: DateComponents(year: 2025, month: $0, day: day))!, payee: payee, amount: amount)
        }
    }

    func testTwoChildBenefitCreditsSameDaySumToMonthlyTotal() throws {
        // You and your wife each receive 625 kr on the same day,
        // every month: the suggestion must be 1250/month, not 625.
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        var tx: [StatementTransaction] = []
        for month in 1...6 {
            let date = cal.date(from: DateComponents(year: 2025, month: month, day: 1))!
            tx.append(StatementTransaction(date: date, payee: "BARNBDR", amount: 625))
            tx.append(StatementTransaction(date: date, payee: "BARNBDR", amount: 625))
        }
        let suggestions = StatementImport.detectRecurring(in: tx)
        let benefit = try XCTUnwrap(suggestions.first { $0.payeeKey == "BARNBDR" })
        XCTAssertEqual(benefit.amount, 1250)
        XCTAssertEqual(benefit.occurrences, 12)
        XCTAssertTrue(benefit.isIncome)
    }

    func testMergesSameBillUnderTwoSpellings() {
        // "Danske Guld" and "Danske Guld Eléni…" are one bill:
        // same amount, same day, one name is a token-prefix of the other.
        let tx = monthlyTx("Danske Guld", amount: -1200, day: 5)
            + monthlyTx("Danske Guld Eléni Isinger Zambas", amount: -1210, day: 6)
        let suggestions = StatementImport.detectRecurring(in: tx)
        XCTAssertEqual(suggestions.count, 1)
        XCTAssertEqual(suggestions.first?.occurrences, 8)
        XCTAssertTrue(suggestions.first?.payee.contains("Danske Guld") == true)
    }

    func testMergesExactAmountAndDayDespiteDifferentNames() {
        // "BARNBDR" and "Barnbidrag": no shared token, but both
        // are exactly 625 kr on the 19th.
        let tx = monthlyTx("BARNBDR", amount: 625, day: 19)
            + monthlyTx("Barnbidrag", amount: 625, day: 19)
        let suggestions = StatementImport.detectRecurring(in: tx)
        XCTAssertEqual(suggestions.count, 1)
        XCTAssertEqual(suggestions.first?.occurrences, 8)
    }

    func testDoesNotMergeDifferentAmountsSameDay() {
        // Same day, shared first token, but amounts far apart:
        // two different bills.
        let tx = monthlyTx("DNB Bank", amount: -2415, day: 10)
            + monthlyTx("DNB Finans", amount: -1500, day: 10)
        let suggestions = StatementImport.detectRecurring(in: tx)
        XCTAssertEqual(suggestions.count, 2)
    }

    // MARK: - Crash regression: real newest-first signed export
    // Duplicate suggestion ids trapped Dictionary(uniqueKeysWithValues:)
    // in the import view. Signed amounts must be trusted as-is even
    // when the file is newest-first.

    func testNewestFirstSignedFileKeepsSignsAndUniqueIDs() throws {
        let csv = """
        Datum;Kategori;Text;Belopp;Saldo
        2025-03-19;Övriga inkomster;BARNBDR;625,00;5 683,24
        2025-03-19;Övriga inkomster;BARNBDR;625,00;5 058,24
        2025-03-19;Övriga inkomster;KOSTNAD;625,00;4 433,24
        2025-02-19;Övriga inkomster;BARNBDR;625,00;3 000,00
        2025-02-19;Övriga inkomster;KOSTNAD;625,00;2 375,00
        2025-01-19;Övriga inkomster;BARNBDR;625,00;1 500,00
        2025-01-19;Övriga inkomster;KOSTNAD;625,00;875,00
        """
        let tx = try StatementImport.parse(csv)
        XCTAssertEqual(tx.count, 7)
        // Oldest first, and income stays positive.
        XCTAssertEqual(tx.first?.amount, 625)
        XCTAssertEqual(tx.filter { $0.payee == "BARNBDR" }.count, 4)
        XCTAssertTrue(tx.filter { $0.payee == "BARNBDR" }.allSatisfy { $0.amount == 625 })
        let suggestions = StatementImport.detectRecurring(in: tx)
        let ids = suggestions.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count, "suggestion ids must be unique")
    }

    func testParseWithReportCountsSkippedRows() throws {
        let csv = """
        Datum;Text;Belopp
        2025-01-15;HYRESVÄRDEN;-8500,00
        not-a-date;BROKEN;-100,00
        2025-02-15;HYRESVÄRDEN;-8500,00
        2025-03-15;HYRESVÄRDEN;not-an-amount
        2025-03-15;HYRESVÄRDEN;-8500,00
        """
        let report = try StatementImport.parseWithReport(csv)
        XCTAssertEqual(report.transactions.count, 3)
        XCTAssertEqual(report.skippedRows, 2)
        XCTAssertEqual(report.dataRows, 5)
    }
}
