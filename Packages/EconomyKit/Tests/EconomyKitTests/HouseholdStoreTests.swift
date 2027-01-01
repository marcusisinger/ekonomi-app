import XCTest
@testable import EconomyKit

final class HouseholdStoreTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        suiteName = "HouseholdStoreTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    func testStartsWithOneEmptyHousehold() {
        let store = HouseholdStore(defaults: defaults)
        XCTAssertEqual(store.households.count, 1)
        XCTAssertEqual(store.household.name, "")
        XCTAssertTrue(store.household.members.isEmpty)
    }

    func testFirstNamedHouseholdReusesEmptyPlaceholder() {
        let store = HouseholdStore(defaults: defaults)
        let placeholderID = store.household.id

        let household = store.addHousehold(named: "Rudeboksvägen")

        XCTAssertEqual(store.households.count, 1)
        XCTAssertEqual(household.id, placeholderID)
        XCTAssertEqual(store.household.name, "Rudeboksvägen")
        XCTAssertEqual(store.selectedHouseholdID, placeholderID)
    }

    func testAddingHouseholdReusesPlaceholderFromExistingSave() throws {
        let placeholder = Household(name: "")
        let named = Household(name: "Rudeboksvägen")
        defaults.set(try JSONEncoder().encode([placeholder, named]), forKey: "households")
        let store = HouseholdStore(defaults: defaults)

        let added = store.addHousehold(named: "Sommarstugan")

        XCTAssertEqual(store.households.count, 2)
        XCTAssertEqual(added.id, placeholder.id)
        XCTAssertFalse(store.households.contains { $0.name.isEmpty })
    }

    func testLegacySingleHouseholdMigrates() throws {
        let legacy = Household(name: "Gamla villan", members: [HouseholdMember(name: "Anna")])
        let data = try JSONEncoder().encode(legacy)
        // Encode the legacy shape: no id, single object under "household".
        var json = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        json.removeValue(forKey: "id")
        defaults.set(try JSONSerialization.data(withJSONObject: json), forKey: "household")

        let store = HouseholdStore(defaults: defaults)
        XCTAssertEqual(store.households.count, 1)
        XCTAssertEqual(store.household.name, "Gamla villan")
        XCTAssertEqual(store.household.members.map(\.name), ["Anna"])
        XCTAssertEqual(store.selectedMember?.name, "Anna")
    }

    func testAddAndSwitchHousehold() {
        let store = HouseholdStore(defaults: defaults)
        store.renameHousehold(to: "Första")
        let member = store.addMember(named: "Marcus")

        let second = store.addHousehold(named: "Andra")
        XCTAssertEqual(store.households.count, 2)
        XCTAssertEqual(store.household.id, second.id)
        XCTAssertTrue(store.household.members.isEmpty)
        XCTAssertNil(store.selectedMember)

        store.selectHousehold(id: store.households.first?.id)
        XCTAssertEqual(store.household.name, "Första")
        XCTAssertEqual(store.selectedMember?.id, member.id)
    }

    func testMemberEditsAffectOnlySelectedHousehold() {
        let store = HouseholdStore(defaults: defaults)
        store.renameHousehold(to: "A")
        let anna = store.addMember(named: "Anna")
        let bHouse = store.addHousehold(named: "B")
        let bertil = store.addMember(named: "Bertil")

        store.renameMember(id: bertil.id, to: "Bertil Andersson")
        store.renameHousehold(to: "B-renamed")
        XCTAssertEqual(store.household.members.map(\.name), ["Bertil Andersson"])

        store.selectHousehold(id: store.households.first?.id)
        XCTAssertEqual(store.household.name, "A")
        XCTAssertEqual(store.household.members.map(\.name), ["Anna"])
        XCTAssertEqual(store.household.members.first?.id, anna.id)
        XCTAssertEqual(bHouse.name, "B") // snapshot unchanged; live household renamed
        XCTAssertEqual(store.households.last?.name, "B-renamed")
    }

    func testRemoveSelectedHouseholdFallsBackToFirst() {
        let store = HouseholdStore(defaults: defaults)
        store.renameHousehold(to: "A")
        let b = store.addHousehold(named: "B")
        XCTAssertEqual(store.household.name, "B")

        store.removeHousehold(id: b.id)
        XCTAssertEqual(store.households.count, 1)
        XCTAssertEqual(store.household.name, "A")
    }

    func testLastHouseholdCannotBeRemoved() {
        let store = HouseholdStore(defaults: defaults)
        store.removeHousehold(id: store.household.id)
        XCTAssertEqual(store.households.count, 1)
    }

    func testPersistenceRoundTrips() {
        let first = HouseholdStore(defaults: defaults)
        first.renameHousehold(to: "Persisted")
        let member = first.addMember(named: "Pelle")
        first.selectMember(id: member.id)

        let reopened = HouseholdStore(defaults: defaults)
        XCTAssertEqual(reopened.household.name, "Persisted")
        XCTAssertEqual(reopened.selectedMember?.name, "Pelle")
    }

    func testRemovingSelectedMemberFallsBackToFirst() {
        let store = HouseholdStore(defaults: defaults)
        let anna = store.addMember(named: "Anna")
        let bertil = store.addMember(named: "Bertil")
        store.selectMember(id: bertil.id)

        store.removeMember(id: bertil.id)
        XCTAssertEqual(store.selectedMember?.id, anna.id)
    }

    func testRemoveMemberClearsTheirParentalBenefit() {
        let store = HouseholdStore(defaults: defaults)
        let anna = store.addMember(named: "Anna")
        let bertil = store.addMember(named: "Bertil")
        EconomyStore.shared.update { values in
            values.upsertParentalBenefit(id: anna.id, name: "Anna", monthly: 20_000)
            values.upsertParentalBenefit(id: bertil.id, name: "Bertil", monthly: 18_500)
        }

        store.removeMember(id: bertil.id)

        XCTAssertEqual(EconomyStore.shared.values.parentalLeaveMonthly, 20_000)
        XCTAssertEqual(EconomyStore.shared.values.parentalLeaveByPerson.map(\.id), [anna.id])

        // Removing the last member clears the aggregate entirely.
        store.removeMember(id: anna.id)
        XCTAssertNil(EconomyStore.shared.values.parentalLeaveMonthly)
        XCTAssertTrue(EconomyStore.shared.values.parentalLeaveByPerson.isEmpty)
    }
}
