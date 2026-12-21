import XCTest
@testable import EconomyKit

final class ProTrialTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        suiteName = "ProTrialTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    func testTrialStartsOnFirstLaunch() {
        ProTrial.startIfNeeded(in: defaults)
        XCTAssertTrue(ProTrial.isActive(in: defaults))
        XCTAssertEqual(ProTrial.daysRemaining(in: defaults), 7)
    }

    func testTrialIsNotRestartedOnSecondLaunch() {
        ProTrial.startIfNeeded(in: defaults)
        let start = defaults.object(forKey: "proTrialStart") as? Date
        ProTrial.startIfNeeded(in: defaults)
        XCTAssertEqual(defaults.object(forKey: "proTrialStart") as? Date, start)
        XCTAssertTrue(ProTrial.isActive(in: defaults))
    }

    func testExpiredTrial() {
        defaults.set(Date().addingTimeInterval(-8 * 24 * 60 * 60), forKey: "proTrialStart")
        XCTAssertFalse(ProTrial.isActive(in: defaults))
        XCTAssertEqual(ProTrial.daysRemaining(in: defaults), 0)
    }

    func testMidTrialDaysRemaining() {
        defaults.set(Date().addingTimeInterval(-3 * 24 * 60 * 60), forKey: "proTrialStart")
        XCTAssertTrue(ProTrial.isActive(in: defaults))
        XCTAssertEqual(ProTrial.daysRemaining(in: defaults), 4)
    }

    func testNoTrialRecordedIsInactive() {
        XCTAssertFalse(ProTrial.isActive(in: defaults))
        XCTAssertEqual(ProTrial.daysRemaining(in: defaults), 0)
    }
}
