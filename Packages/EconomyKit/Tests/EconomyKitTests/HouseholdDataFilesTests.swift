import Foundation
import XCTest
@testable import EconomyKit

final class HouseholdDataFilesTests: XCTestCase {
    private var dir: URL!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("household-data-files-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: dir)
    }

    private func write(_ text: String, kind: HouseholdDataFiles.Kind, householdID: UUID?) throws {
        let url = HouseholdDataFiles.url(in: dir, kind: kind, householdID: householdID)
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    private func read(kind: HouseholdDataFiles.Kind, householdID: UUID?) throws -> String {
        try String(contentsOf: HouseholdDataFiles.url(in: dir, kind: kind, householdID: householdID), encoding: .utf8)
    }

    func testFileNames() {
        let id = UUID()
        XCTAssertEqual(HouseholdDataFiles.fileName(kind: .categories, householdID: nil), "categories.data")
        XCTAssertEqual(HouseholdDataFiles.fileName(kind: .loans, householdID: nil), "loans.data")
        XCTAssertEqual(HouseholdDataFiles.fileName(kind: .categories, householdID: id), "categories-\(id.uuidString).data")
        XCTAssertEqual(HouseholdDataFiles.fileName(kind: .loans, householdID: id), "loans-\(id.uuidString).data")
    }

    func testPreserveCorruptFileMovesOriginalAside() throws {
        let id = UUID()
        let url = HouseholdDataFiles.url(in: dir, kind: .categories, householdID: id)
        try "not json".write(to: url, atomically: true, encoding: .utf8)

        let backup = try HouseholdDataFiles.preserveCorruptFile(at: url)

        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
        XCTAssertEqual(try String(contentsOf: backup, encoding: .utf8), "not json")
    }

    func testMigrationClaimsLegacyFileForFirstHousehold() throws {
        try write("legacy", kind: .categories, householdID: nil)
        let first = UUID()
        HouseholdDataFiles.migrateLegacyIfNeeded(kind: .categories, householdID: first, in: dir)
        XCTAssertEqual(try read(kind: .categories, householdID: first), "legacy")

        // A second household must not inherit the same legacy data.
        let second = UUID()
        HouseholdDataFiles.migrateLegacyIfNeeded(kind: .categories, householdID: second, in: dir)
        XCTAssertFalse(FileManager.default.fileExists(
            atPath: HouseholdDataFiles.url(in: dir, kind: .categories, householdID: second).path))
    }

    func testMigrationDoesNotOverwriteExistingHouseholdFile() throws {
        try write("legacy", kind: .loans, householdID: nil)
        let id = UUID()
        try write("mine", kind: .loans, householdID: id)
        HouseholdDataFiles.migrateLegacyIfNeeded(kind: .loans, householdID: id, in: dir)
        XCTAssertEqual(try read(kind: .loans, householdID: id), "mine")
    }

    func testMigrationWithoutLegacyFileIsNoOp() {
        HouseholdDataFiles.migrateLegacyIfNeeded(kind: .categories, householdID: UUID(), in: dir)
        XCTAssertFalse(FileManager.default.fileExists(
            atPath: HouseholdDataFiles.url(in: dir, kind: .categories, householdID: nil).path))
    }

    func testCopyHouseholdData() throws {
        let source = UUID(), destination = UUID()
        try write("cats", kind: .categories, householdID: source)
        try write("loans", kind: .loans, householdID: source)
        XCTAssertTrue(try HouseholdDataFiles.copyHouseholdData(from: source, to: destination, in: dir))
        XCTAssertEqual(try read(kind: .categories, householdID: destination), "cats")
        XCTAssertEqual(try read(kind: .loans, householdID: destination), "loans")
    }

    func testCopySkipsMissingFiles() throws {
        let source = UUID(), destination = UUID()
        try write("cats", kind: .categories, householdID: source)
        XCTAssertTrue(try HouseholdDataFiles.copyHouseholdData(from: source, to: destination, in: dir))
        XCTAssertFalse(FileManager.default.fileExists(
            atPath: HouseholdDataFiles.url(in: dir, kind: .loans, householdID: destination).path))
        XCTAssertFalse(try HouseholdDataFiles.copyHouseholdData(from: UUID(), to: UUID(), in: dir))
    }

    func testMissingSourceDoesNotDestroyExistingDestination() throws {
        let source = UUID(), destination = UUID()
        try write("old destination", kind: .categories, householdID: destination)
        XCTAssertFalse(try HouseholdDataFiles.copyHouseholdData(from: source, to: destination, in: dir))
        XCTAssertEqual(try read(kind: .categories, householdID: destination), "old destination")
    }

    func testCopyReplacesDestinationOnlyAfterReadingSource() throws {
        let source = UUID(), destination = UUID()
        try write("new", kind: .categories, householdID: source)
        try write("old", kind: .categories, householdID: destination)
        XCTAssertTrue(try HouseholdDataFiles.copyHouseholdData(from: source, to: destination, in: dir))
        XCTAssertEqual(try read(kind: .categories, householdID: destination), "new")
    }

    func testDeleteHouseholdData() throws {
        let id = UUID(), other = UUID()
        try write("cats", kind: .categories, householdID: id)
        try write("loans", kind: .loans, householdID: id)
        try write("other", kind: .categories, householdID: other)
        try HouseholdDataFiles.deleteHouseholdData(householdID: id, in: dir)
        XCTAssertFalse(FileManager.default.fileExists(
            atPath: HouseholdDataFiles.url(in: dir, kind: .categories, householdID: id).path))
        XCTAssertFalse(FileManager.default.fileExists(
            atPath: HouseholdDataFiles.url(in: dir, kind: .loans, householdID: id).path))
        XCTAssertEqual(try read(kind: .categories, householdID: other), "other")
    }
}
