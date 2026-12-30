import XCTest
@testable import EconomyKit

final class TipScheduleTests: XCTestCase {
    func testNeverDismissedTipShows() {
        XCTAssertTrue(TipSchedule.shouldShow(dismissedAt: 0, now: 1_000_000))
    }

    func testDismissedTipStaysHiddenDuringCooldown() {
        let dismissedAt = 1_000_000.0
        XCTAssertFalse(TipSchedule.shouldShow(
            dismissedAt: dismissedAt,
            now: dismissedAt + TipSchedule.defaultCooldown - 1
        ))
    }

    func testDismissedTipShowsAgainAfterCooldown() {
        let dismissedAt = 1_000_000.0
        XCTAssertTrue(TipSchedule.shouldShow(
            dismissedAt: dismissedAt,
            now: dismissedAt + TipSchedule.defaultCooldown
        ))
    }

    func testZeroCooldownDoesNotHideTip() {
        XCTAssertTrue(TipSchedule.shouldShow(
            dismissedAt: 1_000_000,
            now: 1_000_000,
            cooldown: 0
        ))
    }
}
