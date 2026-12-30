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

        store.update { $0.budgetBalance = 32_000 }
        XCTAssertEqual(seen.count, 2)
        XCTAssertEqual(seen.last?.budgetBalance, 32_000)
    }

    func testNoNotificationWhenNothingChanges() {
        let store = EconomyStore()
        var count = 0
        let token = store.observe { _, _ in count += 1 }
        defer { store.removeObserver(token) }

        store.update { $0.budgetBalance = nil } // already nil
        XCTAssertEqual(count, 1) // only the initial call
    }

    func testRemovedObserverStopsReceiving() {
        let store = EconomyStore()
        var count = 0
        let token = store.observe { _, _ in count += 1 } // runs once immediately
        XCTAssertEqual(count, 1)
        store.removeObserver(token)
        store.update { $0.budgetBalance = 1 }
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
        store.update { $0.budgetBalance = 100 }
        var snapshot = store.values
        snapshot.budgetBalance = 999
        XCTAssertEqual(store.values.budgetBalance, 100)
    }

    func testSetLanguageNormalizesAndRejectsInvalidValues() {
        let store = EconomyStore()
        var seen: [EconomyValues] = []
        let token = store.observe { values, _ in seen.append(values) }
        defer { store.removeObserver(token) }

        // Move to the opposite of the host's default locale so the change
        // always notifies, whatever language the test machine uses.
        let other = store.values.languageCode == "sv" ? "en" : "sv"
        store.setLanguage(other.uppercased())
        XCTAssertEqual(store.values.languageCode, other)
        XCTAssertEqual(seen.last?.languageCode, other)
        XCTAssertEqual(seen.count, 2) // initial value plus one valid change

        store.setLanguage("de")
        XCTAssertEqual(store.values.languageCode, other)
        XCTAssertEqual(seen.count, 2)
    }

    func testUpsertParentalBenefitKeepsOtherPersons() {
        var values = EconomyValues()
        let marcus = UUID()
        let eleni = UUID()
        values.upsertParentalBenefit(id: marcus, name: "Marcus", monthly: 20_000)
        values.upsertParentalBenefit(id: eleni, name: "Eléni", monthly: 18_500)
        XCTAssertEqual(values.parentalLeaveByPerson.count, 2)
        XCTAssertEqual(values.parentalLeaveMonthly, 38_500) // aggregate = sum
        // Re-calculating for Marcus updates only his entry.
        values.upsertParentalBenefit(id: marcus, name: "Marcus", monthly: 21_000)
        XCTAssertEqual(values.parentalLeaveByPerson.count, 2)
        XCTAssertEqual(values.parentalLeaveByPerson.first { $0.id == marcus }?.monthly, 21_000)
        XCTAssertEqual(values.parentalLeaveByPerson.first { $0.id == eleni }?.monthly, 18_500)
        XCTAssertEqual(values.parentalLeaveMonthly, 39_500)
    }

    func testRemoveParentalBenefitOnlyRemovesThatPerson() {
        var values = EconomyValues()
        let marcus = UUID()
        let eleni = UUID()
        values.upsertParentalBenefit(id: marcus, name: "Marcus", monthly: 20_000)
        values.upsertParentalBenefit(id: eleni, name: "Eléni", monthly: 18_500)
        values.removeParentalBenefit(id: marcus)
        XCTAssertEqual(values.parentalLeaveByPerson.map(\.id), [eleni])
        XCTAssertEqual(values.parentalLeaveMonthly, 18_500)
        values.removeParentalBenefit(id: eleni)
        XCTAssertTrue(values.parentalLeaveByPerson.isEmpty)
        XCTAssertNil(values.parentalLeaveMonthly)
    }

    func testHouseholdSnapshotsRestoreParentalBenefitsAndPension() {
        let store = EconomyStore()
        let householdA = UUID()
        let householdB = UUID()
        let memberA = UUID()
        let memberB = UUID()

        store.selectHousehold(id: householdA)
        store.update { values in
            values.upsertParentalBenefit(id: memberA, name: "A", monthly: 20_000)
            values.pensionAccrualMonthly = 1_000
        }
        store.selectHousehold(id: householdB)
        XCTAssertTrue(store.values.parentalLeaveByPerson.isEmpty)
        XCTAssertNil(store.values.parentalLeaveMonthly)
        XCTAssertNil(store.values.pensionAccrualMonthly)

        store.update { values in
            values.upsertParentalBenefit(id: memberB, name: "B", monthly: 30_000)
            values.pensionAccrualMonthly = 2_000
        }
        store.selectHousehold(id: householdA)
        XCTAssertEqual(store.values.parentalLeaveByPerson.map(\.id), [memberA])
        XCTAssertEqual(store.values.parentalLeaveMonthly, 20_000)
        XCTAssertEqual(store.values.pensionAccrualMonthly, 1_000)

        store.selectHousehold(id: householdB)
        XCTAssertEqual(store.values.parentalLeaveByPerson.map(\.id), [memberB])
        XCTAssertEqual(store.values.parentalLeaveMonthly, 30_000)
        XCTAssertEqual(store.values.pensionAccrualMonthly, 2_000)
    }

    func testHouseholdSnapshotKeepsAggregateWithoutMember() {
        let store = EconomyStore()
        let householdA = UUID()
        let householdB = UUID()
        store.selectHousehold(id: householdA)
        store.update { $0.parentalLeaveMonthly = 12_000 }
        store.selectHousehold(id: householdB)
        XCTAssertNil(store.values.parentalLeaveMonthly)
        store.selectHousehold(id: householdA)
        XCTAssertEqual(store.values.parentalLeaveMonthly, 12_000)
    }

    func testIncomeSnapshotsAreConsumedOnlyForSelectedHousehold() {
        let store = EconomyStore()
        let householdA = UUID()
        let householdB = UUID()
        let memberID = UUID()
        let snapshotA = EconomyValues.HouseholdIncomeSnapshot(amount: 32_000, title: "Lön — Marcus", householdID: householdA, memberID: memberID)
        let snapshotB = EconomyValues.HouseholdIncomeSnapshot(amount: 28_000, title: "Lön — Marcus", householdID: householdB, memberID: memberID)
        store.enqueueIncomeSnapshot(snapshotA)
        store.enqueueIncomeSnapshot(snapshotB)

        // Consuming in another household must not lose the queued snapshot.
        XCTAssertTrue(store.consumeIncomeSnapshots(for: UUID()).isEmpty)
        XCTAssertEqual(store.pendingIncomeSnapshots, [snapshotA, snapshotB])
        XCTAssertEqual(store.consumeIncomeSnapshots(for: householdB), [snapshotB])
        XCTAssertEqual(store.pendingIncomeSnapshots, [snapshotA])
        XCTAssertEqual(store.consumeIncomeSnapshots(for: householdA), [snapshotA])
        XCTAssertTrue(store.pendingIncomeSnapshots.isEmpty)
        XCTAssertTrue(store.consumeIncomeSnapshots(for: householdA).isEmpty)
    }
}