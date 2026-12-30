#if canImport(SwiftUI)
import XCTest
@testable import SalaryFeature

/// Full-time salary is a per-member, optional convenience for part-time
/// workers — it must never leak between members or fall back to the
/// shared monthly salary.
final class CalcSettingsFullTimeTests: XCTestCase {

    override func setUp() {
        super.setUp()
        UserDefaults.standard.removeObject(forKey: "fullTimeSalaryByMember")
    }

    override func tearDown() {
        UserDefaults.standard.removeObject(forKey: "fullTimeSalaryByMember")
        super.tearDown()
    }

    func testFullTimeSalaryIsPerMember() {
        let settings = CalcSettings()
        let a = UUID(), b = UUID()
        settings.setFullTimeSalary(40_000, forMemberID: a)
        XCTAssertEqual(settings.fullTimeSalary(forMemberID: a), 40_000)
        XCTAssertNil(settings.fullTimeSalary(forMemberID: b))
        XCTAssertNil(settings.fullTimeSalary(forMemberID: nil))
    }

    func testFullTimeSalaryPersistsAndCanBeCleared() {
        let a = UUID()
        CalcSettings().setFullTimeSalary(40_000, forMemberID: a)
        XCTAssertEqual(CalcSettings().fullTimeSalary(forMemberID: a), 40_000)
        CalcSettings().setFullTimeSalary(nil, forMemberID: a)
        XCTAssertNil(CalcSettings().fullTimeSalary(forMemberID: a))
    }

    func testFirstFullTimeSalaryKeepsMonthlySalary() {
        let settings = CalcSettings()
        let a = UUID()
        settings.setSalary(32_000, forMemberID: a)
        settings.setFullTimeSalary(40_000, forMemberID: a)
        XCTAssertEqual(settings.salary(forMemberID: a), 32_000) // 80% degree implied, salary untouched
    }

    func testChangingFullTimeSalaryRescalesMonthlyKeepingDegree() {
        let settings = CalcSettings()
        let a = UUID()
        settings.setSalary(32_000, forMemberID: a)
        settings.setFullTimeSalary(40_000, forMemberID: a)
        settings.setFullTimeSalary(50_000, forMemberID: a)
        XCTAssertEqual(settings.salary(forMemberID: a), 40_000) // still 80%
    }

    func testClearingFullTimeSalaryKeepsMonthlySalary() {
        let settings = CalcSettings()
        let a = UUID()
        settings.setSalary(32_000, forMemberID: a)
        settings.setFullTimeSalary(40_000, forMemberID: a)
        settings.setFullTimeSalary(nil, forMemberID: a)
        XCTAssertEqual(settings.salary(forMemberID: a), 32_000)
        XCTAssertNil(settings.fullTimeSalary(forMemberID: a))
    }

    func testChangingFullTimeSalaryWithoutMonthlyCreatesNone() {
        let settings = CalcSettings()
        let a = UUID()
        settings.setFullTimeSalary(40_000, forMemberID: a)
        settings.setFullTimeSalary(50_000, forMemberID: a)
        XCTAssertEqual(settings.salary(forMemberID: a), 0)
    }

    func testEmploymentDegree() {
        XCTAssertEqual(CalcSettings.employmentDegree(monthly: 20_000, fullTime: 40_000), 50)
        XCTAssertEqual(CalcSettings.employmentDegree(monthly: 30_000, fullTime: 40_000), 75)
        XCTAssertEqual(CalcSettings.employmentDegree(monthly: 25_000, fullTime: 40_000), 63) // 62.5 rounds up
        XCTAssertEqual(CalcSettings.employmentDegree(monthly: 40_000, fullTime: 40_000), 100)
        XCTAssertNil(CalcSettings.employmentDegree(monthly: 20_000, fullTime: nil))
        XCTAssertNil(CalcSettings.employmentDegree(monthly: 0, fullTime: 40_000))
        XCTAssertNil(CalcSettings.employmentDegree(monthly: 20_000, fullTime: 0))
    }
}
#endif
