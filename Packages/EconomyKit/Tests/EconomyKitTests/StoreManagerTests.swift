import XCTest
@testable import EconomyKit

final class ProTrialTests: XCTestCase {
    func testTrialIsInactiveBeforePurchase() {
        XCTAssertFalse(ProTrial.isActive(startDate: nil))
        XCTAssertEqual(ProTrial.daysRemaining(startDate: nil), 0)
    }

    func testTrialStartsAtReceiptPurchaseDate() {
        let start = Date()
        XCTAssertTrue(ProTrial.isActive(startDate: start, now: start))
        XCTAssertEqual(ProTrial.daysRemaining(startDate: start, now: start), 7)
    }

    func testExpiredTrial() {
        let start = Date().addingTimeInterval(-8 * 24 * 60 * 60)
        XCTAssertFalse(ProTrial.isActive(startDate: start))
        XCTAssertEqual(ProTrial.daysRemaining(startDate: start), 0)
    }

    func testMidTrialDaysRemaining() {
        let start = Date().addingTimeInterval(-3 * 24 * 60 * 60)
        XCTAssertTrue(ProTrial.isActive(startDate: start))
        XCTAssertEqual(ProTrial.daysRemaining(startDate: start), 4)
    }

    func testTrialDoesNotStartAutomatically() {
        // There is deliberately no startIfNeeded API: a first launch must not
        // unlock Pro until the free IAP transaction has been purchased.
        XCTAssertFalse(ProTrial.isActive(startDate: nil))
    }
}
