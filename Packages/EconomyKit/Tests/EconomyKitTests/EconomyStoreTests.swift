import XCTest
@testable import EconomyKit

final class EconomyStoreTests: XCTestCase {
    func testUpdateNotifiesObservers() {
        let store = EconomyStore()
        var seen: [EconomyValues] = []
        let token = store.observe { values, _ in seen.append(values) }
        defer { store.removeObserver(token) }

        // observe() fires immediately with current (empty) values.
        XCTAssertEqual(seen.count, 1)

        store.update { $0.netSalaryMonthly = 32_000 }
        XCTAssertEqual(seen.count, 2)
        XCTAssertEqual(seen.last?.netSalaryMonthly, 32_000)
    }

    func testNoNotificationWhenNothingChanges() {
        let store = EconomyStore()
        var count = 0
        let token = store.observe { _, _ in count += 1 }
        defer { store.removeObserver(token) }

        store.update { $0.netSalaryMonthly = nil } // already nil
        XCTAssertEqual(count, 1) // only the initial call
    }

    func testRemovedObserverStopsReceiving() {
        let store = EconomyStore()
        var count = 0
        let token = store.observe { _, _ in count += 1 } // runs once immediately
        XCTAssertEqual(count, 1)
        store.removeObserver(token)
        store.update { $0.netSalaryMonthly = 1 }
        XCTAssertEqual(count, 1) // no further notifications after removal
    }

    func testTabRequestAndConsume() {
        let store = EconomyStore()
        var notifications = 0
        var lastTab: EconomyTab?
        let token = store.observe { _, tab in notifications += 1; lastTab = tab }
        defer { store.removeObserver(token) }

        XCTAssertEqual(notifications, 1) // initial call
        XCTAssertNil(store.pendingTabRequest)

        store.requestTab(.skuldfri)
        XCTAssertEqual(store.pendingTabRequest, .skuldfri)
        XCTAssertEqual(lastTab, .skuldfri)
        XCTAssertEqual(notifications, 2)

        // Requesting the same tab again does not re-notify.
        store.requestTab(.skuldfri)
        XCTAssertEqual(notifications, 2)
        XCTAssertEqual(store.pendingTabRequest, .skuldfri)

        let consumed = store.consumeTabRequest()
        XCTAssertEqual(consumed, .skuldfri)
        XCTAssertNil(store.pendingTabRequest)
        XCTAssertNil(store.consumeTabRequest())
    }

    func testValuesAreIndependentCopies() {
        let store = EconomyStore()
        store.update { $0.netSalaryMonthly = 100 }
        var snapshot = store.values
        snapshot.netSalaryMonthly = 999
        XCTAssertEqual(store.values.netSalaryMonthly, 100)
    }
}