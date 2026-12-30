#if canImport(SwiftUI)
import XCTest
@testable import SalaryFeature

/// SGI full-time flag: when a member has a full-time salary stored and no
/// explicit SGI choice, the föräldrapenning calculation assumes the SGI is
/// protected at full-time level (the Fkassa view warns about this). An
/// explicit choice always wins, and one member's choice never leaks into
/// another member's.
final class CalcSettingsSgiFlagTests: XCTestCase {

    override func setUp() {
        super.setUp()
        UserDefaults.standard.removeObject(forKey: "sgiFullTimeByMember")
        UserDefaults.standard.removeObject(forKey: "fullTimeSalaryByMember")
        UserDefaults.standard.removeObject(forKey: "salaryByMember")
        UserDefaults.standard.removeObject(forKey: "hideSgiWarning")
    }

    override func tearDown() {
        UserDefaults.standard.removeObject(forKey: "sgiFullTimeByMember")
        UserDefaults.standard.removeObject(forKey: "fullTimeSalaryByMember")
        UserDefaults.standard.removeObject(forKey: "salaryByMember")
        UserDefaults.standard.removeObject(forKey: "hideSgiWarning")
        super.tearDown()
    }

    func testDefaultsToFullTimeWhenFullTimeSalaryKnown() {
        let settings = CalcSettings()
        let a = UUID()
        XCTAssertFalse(settings.sgiUsesFullTime(forMemberID: a))
        settings.setFullTimeSalary(40_000, forMemberID: a)
        XCTAssertTrue(settings.sgiUsesFullTime(forMemberID: a))
    }

    func testExplicitPartTimeChoiceOverridesFullTimeDefault() {
        let settings = CalcSettings()
        let a = UUID()
        settings.setFullTimeSalary(40_000, forMemberID: a)
        settings.setSgiUsesFullTime(false, forMemberID: a)
        XCTAssertFalse(settings.sgiUsesFullTime(forMemberID: a))
    }

    func testExplicitFullTimeChoiceWithoutStoredFullTimeSalary() {
        // Flag alone does not conjure a full-time salary; the view falls
        // back to the monthly salary when none is stored.
        let settings = CalcSettings()
        let a = UUID()
        settings.setSgiUsesFullTime(true, forMemberID: a)
        XCTAssertTrue(settings.sgiUsesFullTime(forMemberID: a))
        XCTAssertNil(settings.fullTimeSalary(forMemberID: a))
    }

    func testSgiFlagIsPerMember() {
        let settings = CalcSettings()
        let a = UUID(), b = UUID()
        settings.setFullTimeSalary(40_000, forMemberID: a)
        settings.setFullTimeSalary(40_000, forMemberID: b)
        settings.setSgiUsesFullTime(false, forMemberID: a)
        XCTAssertFalse(settings.sgiUsesFullTime(forMemberID: a))
        XCTAssertTrue(settings.sgiUsesFullTime(forMemberID: b))
    }

    func testSgiFlagPersistsAcrossInstances() {
        let a = UUID()
        CalcSettings().setFullTimeSalary(40_000, forMemberID: a)
        CalcSettings().setSgiUsesFullTime(false, forMemberID: a)
        XCTAssertFalse(CalcSettings().sgiUsesFullTime(forMemberID: a))
    }

    func testHideSgiWarningDefaultsToFalse() {
        XCTAssertFalse(CalcSettings().hideSgiWarning)
    }

    func testHideSgiWarningPersistsAcrossInstances() {
        CalcSettings().hideSgiWarning = true
        XCTAssertTrue(CalcSettings().hideSgiWarning)
        CalcSettings().hideSgiWarning = false
        XCTAssertFalse(CalcSettings().hideSgiWarning)
    }

    func testClearingFullTimeSalaryClearsTheDefault() {
        let settings = CalcSettings()
        let a = UUID()
        settings.setFullTimeSalary(40_000, forMemberID: a)
        XCTAssertTrue(settings.sgiUsesFullTime(forMemberID: a))
        settings.setFullTimeSalary(nil, forMemberID: a)
        XCTAssertFalse(settings.sgiUsesFullTime(forMemberID: a))
    }
}
#endif
