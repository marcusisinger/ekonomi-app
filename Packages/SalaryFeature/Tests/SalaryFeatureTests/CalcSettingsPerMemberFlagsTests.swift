#if canImport(SwiftUI)
import XCTest
@testable import SalaryFeature

/// Kyrka (church tax) and fack (parental pay) are per-member flags with
/// a shared default: a member with no own value falls back to the global
/// flag, and setting one member must never leak into another member.
final class CalcSettingsPerMemberFlagsTests: XCTestCase {

    override func setUp() {
        super.setUp()
        UserDefaults.standard.removeObject(forKey: "kyrkaByMember")
        UserDefaults.standard.removeObject(forKey: "fackByMember")
        UserDefaults.standard.removeObject(forKey: "kyrka")
        UserDefaults.standard.removeObject(forKey: "fack")
    }

    override func tearDown() {
        UserDefaults.standard.removeObject(forKey: "kyrkaByMember")
        UserDefaults.standard.removeObject(forKey: "fackByMember")
        UserDefaults.standard.removeObject(forKey: "kyrka")
        UserDefaults.standard.removeObject(forKey: "fack")
        super.tearDown()
    }

    func testKyrkaFallsBackToGlobalDefault() {
        let settings = CalcSettings()
        XCTAssertFalse(settings.kyrka(forMemberID: UUID()))
        settings.setKyrka(true, forMemberID: nil)
        XCTAssertTrue(settings.kyrka(forMemberID: UUID()))
        XCTAssertTrue(settings.kyrka(forMemberID: nil))
    }

    func testKyrkaIsPerMemberAndOverridesDefault() {
        let settings = CalcSettings()
        let a = UUID(), b = UUID()
        settings.setKyrka(true, forMemberID: nil)   // shared default
        settings.setKyrka(false, forMemberID: a)    // a opts out
        XCTAssertFalse(settings.kyrka(forMemberID: a))
        XCTAssertTrue(settings.kyrka(forMemberID: b))
        XCTAssertTrue(settings.kyrka(forMemberID: nil))
    }

    func testFackFallsBackToGlobalDefault() {
        let settings = CalcSettings()
        XCTAssertFalse(settings.fack(forMemberID: UUID()))
        settings.setFack(true, forMemberID: nil)
        XCTAssertTrue(settings.fack(forMemberID: UUID()))
        XCTAssertTrue(settings.fack(forMemberID: nil))
    }

    func testFackIsPerMemberAndOverridesDefault() {
        let settings = CalcSettings()
        let a = UUID(), b = UUID()
        settings.setFack(true, forMemberID: nil)   // shared default
        settings.setFack(false, forMemberID: a)    // a opts out
        XCTAssertFalse(settings.fack(forMemberID: a))
        XCTAssertTrue(settings.fack(forMemberID: b))
        XCTAssertTrue(settings.fack(forMemberID: nil))
    }

    func testPerMemberFlagsPersistAcrossInstances() {
        let a = UUID()
        CalcSettings().setKyrka(true, forMemberID: a)
        CalcSettings().setFack(true, forMemberID: a)
        let reloaded = CalcSettings()
        XCTAssertTrue(reloaded.kyrka(forMemberID: a))
        XCTAssertTrue(reloaded.fack(forMemberID: a))
        // A different member still sees the (false) defaults.
        XCTAssertFalse(reloaded.kyrka(forMemberID: UUID()))
        XCTAssertFalse(reloaded.fack(forMemberID: UUID()))
    }
}
#endif
