import XCTest
import Foundation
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

    func testTipPreferencesPersistAndReset() {
        let suiteName = UUID().uuidString
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = EconomyStore(defaults: defaults)
        XCTAssertTrue(store.values.tipsEnabled)
        store.setTipsEnabled(false)
        store.dismissAmortizationTip(at: Date(timeIntervalSince1970: 1_000_000))

        let restored = EconomyStore(defaults: defaults)
        XCTAssertFalse(restored.values.tipsEnabled)
        XCTAssertEqual(restored.values.amortizationTipDismissedAt, 1_000_000)

        restored.resetTipPreferences()
        XCTAssertTrue(restored.values.tipsEnabled)
        XCTAssertEqual(restored.values.amortizationTipDismissedAt, 0)
    }
}
