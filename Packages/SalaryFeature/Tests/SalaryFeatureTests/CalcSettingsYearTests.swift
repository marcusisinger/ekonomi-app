#if canImport(SwiftUI)
import XCTest
@testable import SalaryFeature

/// The income year must follow the calendar until the user picks one
/// explicitly — and a manual pick (even an older year) must survive.
final class CalcSettingsYearTests: XCTestCase {

    override func setUp() {
        super.setUp()
        UserDefaults.standard.removeObject(forKey: "year")
        UserDefaults.standard.removeObject(forKey: "yearUserSet")
    }

    override func tearDown() {
        UserDefaults.standard.removeObject(forKey: "year")
        UserDefaults.standard.removeObject(forKey: "yearUserSet")
        super.tearDown()
    }

    /// A stored year from before the user ever picked one (e.g. a stale
    /// default) must not stick: reopening in a new year uses the current year.
    func testUnpickedStoredYearDefaultsToCurrentYear() {
        UserDefaults.standard.set(2000, forKey: "year")
        XCTAssertEqual(CalcSettings().år, cur_year)
    }

    func testNoStoredYearDefaultsToCurrentYear() {
        XCTAssertEqual(CalcSettings().år, cur_year)
    }

    func testManuallyPickedOlderYearIsKept() {
        UserDefaults.standard.set(2000, forKey: "year")
        UserDefaults.standard.set(true, forKey: "yearUserSet")
        XCTAssertEqual(CalcSettings().år, 2000)
    }

    /// Changing `år` after init (the Settings stepper) marks it as a
    /// manual pick, so the next launch keeps it.
    func testSettingYearMarksItAsUserSet() {
        let settings = CalcSettings()
        settings.år = 1999
        XCTAssertTrue(UserDefaults.standard.bool(forKey: "yearUserSet"))
        XCTAssertEqual(CalcSettings().år, 1999)
    }
}
#endif
