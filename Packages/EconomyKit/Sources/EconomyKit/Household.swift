import Foundation
#if canImport(Combine)
import Combine
#endif

/// One person in the household (e.g. Marcus, Eléni). Stable id so amounts
/// linked to a person keep following them even if the name is edited.
public struct HouseholdMember: Equatable, Codable, Sendable, Identifiable {
    public var id: UUID
    public var name: String

    public init(id: UUID = UUID(), name: String) {
        self.id = id
        self.name = name
    }
}

/// One household the app is organised around (e.g. "Rudeboksvägen" with
/// members Marcus and Eléni). A person may belong to several households
/// over time (e.g. a new one after a move); switching and managing
/// households happens in Settings, not on the tab views.
///
/// Persisted to UserDefaults as JSON (array under "households"); salary
/// and föräldrapenning amounts can be linked to a named member.
public struct Household: Equatable, Codable, Sendable, Identifiable {
    public var id: UUID
    public var name: String
    public var members: [HouseholdMember]

    public init(id: UUID = UUID(), name: String = "", members: [HouseholdMember] = []) {
        self.id = id
        self.name = name
        self.members = members
    }

    private enum CodingKeys: String, CodingKey { case id, name, members }

    // `id` is optional when decoding: the pre-multi-household format stored
    // a single household without one, so old data migrates cleanly.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try container.decodeIfPresent(String.self, forKey: .name) ?? ""
        members = try container.decodeIfPresent([HouseholdMember].self, forKey: .members) ?? []
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(members, forKey: .members)
    }

    /// The member with the given id, if any.
    public func member(id: UUID?) -> HouseholdMember? {
        guard let id else { return nil }
        return members.first { $0.id == id }
    }
}

#if canImport(Combine)
/// Observable, persistent holder for the households. Shared instance so the
/// Settings screen, the Lön tab and F-kassan all observe the same data.
///
/// `household` is the currently selected household (falling back to the
/// first one when the stored pick is stale); all rename/add/remove member
/// operations act on it.
public final class HouseholdStore: ObservableObject {
    public static let shared = HouseholdStore()

    private static let storageKey = "households"
    private static let legacyStorageKey = "household"
    private static let selectedHouseholdKey = "selectedHouseholdID"
    private static let selectedMemberKey = "selectedMemberID"

    private let defaults: UserDefaults

    @Published public private(set) var households: [Household]
    @Published public var selectedHouseholdID: UUID?
    /// The member whose income is being viewed/calculated. One shared pick
    /// for both Nettolön and Föräldrapenning (they are mutually exclusive).
    @Published public var selectedMemberID: UUID?

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.storageKey),
           let saved = try? JSONDecoder().decode([Household].self, from: data),
           !saved.isEmpty {
            households = saved
        } else if let data = defaults.data(forKey: Self.legacyStorageKey),
                  let saved = try? JSONDecoder().decode(Household.self, from: data) {
            // Migrate the old single-household format.
            households = [saved]
            if let encoded = try? JSONEncoder().encode(households) {
                defaults.set(encoded, forKey: Self.storageKey)
            }
        } else {
            households = [Household()]
        }
        selectedHouseholdID = defaults.string(forKey: Self.selectedHouseholdKey).flatMap(UUID.init(uuidString:))
        if households.first(where: { $0.id == selectedHouseholdID }) == nil {
            selectedHouseholdID = households.first?.id
        }
        selectedMemberID = defaults.string(forKey: Self.selectedMemberKey).flatMap(UUID.init(uuidString:))
        validateMemberPick()
    }

    /// The currently selected household (first one if the pick is stale).
    public var household: Household {
        households.first { $0.id == selectedHouseholdID } ?? households.first ?? Household()
    }

    /// The currently selected member, if the stored id still matches one.
    public var selectedMember: HouseholdMember? {
        household.member(id: selectedMemberID)
    }

    public func selectHousehold(id: UUID?) {
        selectedHouseholdID = id
        if let id {
            defaults.set(id.uuidString, forKey: Self.selectedHouseholdKey)
        } else {
            defaults.removeObject(forKey: Self.selectedHouseholdKey)
        }
        validateMemberPick()
    }

    @discardableResult
    public func addHousehold(named name: String) -> Household {
        if let index = households.firstIndex(where: {
            $0.name.trimmingCharacters(in: .whitespaces).isEmpty && $0.members.isEmpty
        }) {
            households[index].name = name
            households = households
            selectedHouseholdID = households[index].id
            defaults.set(households[index].id.uuidString, forKey: Self.selectedHouseholdKey)
            save()
            validateMemberPick()
            return households[index]
        }
        let household = Household(name: name)
        households.append(household)
        selectedHouseholdID = household.id
        defaults.set(household.id.uuidString, forKey: Self.selectedHouseholdKey)
        save()
        validateMemberPick()
        return household
    }

    /// Removes a household. The last household is never removed, so the app
    /// always has at least one to show.
    public func removeHousehold(id: UUID) {
        guard households.count > 1 else { return }
        let removedMemberIDs = households.first { $0.id == id }?.members.map(\.id) ?? []
        households.removeAll { $0.id == id }
        if selectedHouseholdID == id {
            selectedHouseholdID = households.first?.id
        }
        save()
        validateMemberPick()
        // Drop the removed household's members' parental-leave benefits.
        if !removedMemberIDs.isEmpty {
            EconomyStore.shared.update { values in
                removedMemberIDs.forEach { values.removeParentalBenefit(id: $0) }
            }
        }
    }

    public func selectMember(id: UUID?) {
        selectedMemberID = id
        if let id {
            defaults.set(id.uuidString, forKey: Self.selectedMemberKey)
        } else {
            defaults.removeObject(forKey: Self.selectedMemberKey)
        }
    }

    public func renameHousehold(to name: String) {
        updateSelected { $0.name = name }
    }

    @discardableResult
    public func addMember(named name: String) -> HouseholdMember {
        let member = HouseholdMember(name: name)
        updateSelected { $0.members.append(member) }
        if selectedMemberID == nil { selectMember(id: member.id) }
        return member
    }

    public func renameMember(id: UUID, to name: String) {
        updateSelected { household in
            if let index = household.members.firstIndex(where: { $0.id == id }) {
                household.members[index].name = name
            }
        }
    }

    public func removeMember(id: UUID) {
        updateSelected { $0.members.removeAll { $0.id == id } }
        if selectedMemberID == id { validateMemberPick() }
        // Drop the member's parental-leave benefit too, or it stays
        // orphaned on the Home card after the member is gone.
        EconomyStore.shared.update { $0.removeParentalBenefit(id: id) }
    }

    /// Applies a change to the selected household and persists it.
    private func updateSelected(_ transform: (inout Household) -> Void) {
        guard let index = households.firstIndex(where: { $0.id == selectedHouseholdID }) else { return }
        transform(&households[index])
        households = households // reassign so @Published notifies observers
        save()
    }

    /// Keeps the member pick valid for the selected household: falls back to
    /// its first member (or clears it when the household has none).
    private func validateMemberPick() {
        if household.members.isEmpty {
            selectedMemberID = nil
        } else if household.member(id: selectedMemberID) == nil {
            selectedMemberID = household.members.first?.id
        }
        if let id = selectedMemberID {
            defaults.set(id.uuidString, forKey: Self.selectedMemberKey)
        } else {
            defaults.removeObject(forKey: Self.selectedMemberKey)
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(households) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }
}
#else
/// Linux/test build: same persistence, plain class.
public final class HouseholdStore {
    public static let shared = HouseholdStore()

    private static let storageKey = "households"
    private static let legacyStorageKey = "household"
    private static let selectedHouseholdKey = "selectedHouseholdID"
    private static let selectedMemberKey = "selectedMemberID"

    private let defaults: UserDefaults

    public private(set) var households: [Household]
    public var selectedHouseholdID: UUID?
    public var selectedMemberID: UUID?

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.storageKey),
           let saved = try? JSONDecoder().decode([Household].self, from: data),
           !saved.isEmpty {
            households = saved
        } else if let data = defaults.data(forKey: Self.legacyStorageKey),
                  let saved = try? JSONDecoder().decode(Household.self, from: data) {
            households = [saved]
            if let encoded = try? JSONEncoder().encode(households) {
                defaults.set(encoded, forKey: Self.storageKey)
            }
        } else {
            households = [Household()]
        }
        selectedHouseholdID = defaults.string(forKey: Self.selectedHouseholdKey).flatMap(UUID.init(uuidString:))
        if households.first(where: { $0.id == selectedHouseholdID }) == nil {
            selectedHouseholdID = households.first?.id
        }
        selectedMemberID = defaults.string(forKey: Self.selectedMemberKey).flatMap(UUID.init(uuidString:))
        validateMemberPick()
    }

    public var household: Household {
        households.first { $0.id == selectedHouseholdID } ?? households.first ?? Household()
    }

    public var selectedMember: HouseholdMember? { household.member(id: selectedMemberID) }

    public func selectHousehold(id: UUID?) {
        selectedHouseholdID = id
        if let id {
            defaults.set(id.uuidString, forKey: Self.selectedHouseholdKey)
        } else {
            defaults.removeObject(forKey: Self.selectedHouseholdKey)
        }
        validateMemberPick()
    }

    @discardableResult
    public func addHousehold(named name: String) -> Household {
        if let index = households.firstIndex(where: {
            $0.name.trimmingCharacters(in: .whitespaces).isEmpty && $0.members.isEmpty
        }) {
            households[index].name = name
            selectedHouseholdID = households[index].id
            defaults.set(households[index].id.uuidString, forKey: Self.selectedHouseholdKey)
            save()
            validateMemberPick()
            return households[index]
        }
        let household = Household(name: name)
        households.append(household)
        selectedHouseholdID = household.id
        defaults.set(household.id.uuidString, forKey: Self.selectedHouseholdKey)
        save()
        validateMemberPick()
        return household
    }

    public func removeHousehold(id: UUID) {
        guard households.count > 1 else { return }
        let removedMemberIDs = households.first { $0.id == id }?.members.map(\.id) ?? []
        households.removeAll { $0.id == id }
        if selectedHouseholdID == id {
            selectedHouseholdID = households.first?.id
        }
        save()
        validateMemberPick()
        // Drop the removed household's members' parental-leave benefits.
        if !removedMemberIDs.isEmpty {
            EconomyStore.shared.update { values in
                removedMemberIDs.forEach { values.removeParentalBenefit(id: $0) }
            }
        }
    }

    public func selectMember(id: UUID?) {
        selectedMemberID = id
        if let id {
            defaults.set(id.uuidString, forKey: Self.selectedMemberKey)
        } else {
            defaults.removeObject(forKey: Self.selectedMemberKey)
        }
    }

    public func renameHousehold(to name: String) {
        updateSelected { $0.name = name }
    }

    @discardableResult
    public func addMember(named name: String) -> HouseholdMember {
        let member = HouseholdMember(name: name)
        updateSelected { $0.members.append(member) }
        if selectedMemberID == nil { selectMember(id: member.id) }
        return member
    }

    public func renameMember(id: UUID, to name: String) {
        updateSelected { household in
            if let index = household.members.firstIndex(where: { $0.id == id }) {
                household.members[index].name = name
            }
        }
    }

    public func removeMember(id: UUID) {
        updateSelected { $0.members.removeAll { $0.id == id } }
        if selectedMemberID == id { validateMemberPick() }
        // Drop the member's parental-leave benefit too, or it stays
        // orphaned on the Home card after the member is gone.
        EconomyStore.shared.update { $0.removeParentalBenefit(id: id) }
    }

    private func updateSelected(_ transform: (inout Household) -> Void) {
        guard let index = households.firstIndex(where: { $0.id == selectedHouseholdID }) else { return }
        transform(&households[index])
        save()
    }

    private func validateMemberPick() {
        if household.members.isEmpty {
            selectedMemberID = nil
        } else if household.member(id: selectedMemberID) == nil {
            selectedMemberID = household.members.first?.id
        }
        if let id = selectedMemberID {
            defaults.set(id.uuidString, forKey: Self.selectedMemberKey)
        } else {
            defaults.removeObject(forKey: Self.selectedMemberKey)
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(households) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }
}
#endif
