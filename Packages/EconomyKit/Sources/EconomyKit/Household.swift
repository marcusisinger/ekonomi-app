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

/// The household the whole app is organised around (e.g. "Rudeboksvägen"
/// with members Marcus and Eléni). Persisted to UserDefaults as JSON so it
/// survives restarts; salary and föräldrapenning amounts can be linked to a
/// named member.
public struct Household: Equatable, Codable, Sendable {
    public var name: String
    public var members: [HouseholdMember]

    public init(name: String = "", members: [HouseholdMember] = []) {
        self.name = name
        self.members = members
    }

    /// The member with the given id, if any.
    public func member(id: UUID?) -> HouseholdMember? {
        guard let id else { return nil }
        return members.first { $0.id == id }
    }
}

#if canImport(Combine)
/// Observable, persistent holder for the household. Shared instance so the
/// Settings screen, the Lön tab and F-kassan all observe the same data.
public final class HouseholdStore: ObservableObject {
    public static let shared = HouseholdStore()

    private static let storageKey = "household"

    @Published public private(set) var household: Household
    /// The member whose income is being viewed/calculated. One shared pick
    /// for both Nettolön and Föräldrapenning (they are mutually exclusive).
    @Published public var selectedMemberID: UUID?

    public init(defaults: UserDefaults = .standard) {
        if let data = defaults.data(forKey: Self.storageKey),
           let saved = try? JSONDecoder().decode(Household.self, from: data) {
            household = saved
        } else {
            household = Household()
        }
        selectedMemberID = defaults.string(forKey: "selectedMemberID").flatMap(UUID.init(uuidString:))
        // Default to the first member when the stored pick is missing/stale,
        // so the top-bar chip shows a real name instead of a placeholder.
        if !household.members.isEmpty, household.member(id: selectedMemberID) == nil {
            selectedMemberID = household.members.first?.id
        }
    }

    /// The currently selected member, if the stored id still matches one.
    public var selectedMember: HouseholdMember? {
        household.member(id: selectedMemberID)
    }

    public func selectMember(id: UUID?) {
        selectedMemberID = id
        if let id {
            UserDefaults.standard.set(id.uuidString, forKey: "selectedMemberID")
        } else {
            UserDefaults.standard.removeObject(forKey: "selectedMemberID")
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(household) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }

    public func renameHousehold(to name: String) {
        household.name = name
        save()
    }

    @discardableResult
    public func addMember(named name: String) -> HouseholdMember {
        let member = HouseholdMember(name: name)
        household.members.append(member)
        save()
        if selectedMemberID == nil { selectMember(id: member.id) }
        return member
    }

    public func renameMember(id: UUID, to name: String) {
        guard let index = household.members.firstIndex(where: { $0.id == id }) else { return }
        household.members[index].name = name
        save()
    }

    public func removeMember(id: UUID) {
        household.members.removeAll { $0.id == id }
        save()
    }
}
#else
/// Linux/test build: same persistence, plain class.
public final class HouseholdStore {
    public static let shared = HouseholdStore()
    private static let storageKey = "household"
    public private(set) var household: Household
    public var selectedMemberID: UUID?
    public var selectedMember: HouseholdMember? { household.member(id: selectedMemberID) }

    public init(defaults: UserDefaults = .standard) {
        if let data = defaults.data(forKey: Self.storageKey),
           let saved = try? JSONDecoder().decode(Household.self, from: data) {
            household = saved
        } else {
            household = Household()
        }
        selectedMemberID = defaults.string(forKey: "selectedMemberID").flatMap(UUID.init(uuidString:))
        if !household.members.isEmpty, household.member(id: selectedMemberID) == nil {
            selectedMemberID = household.members.first?.id
        }
    }

    public func selectMember(id: UUID?) {
        selectedMemberID = id
        if let id { UserDefaults.standard.set(id.uuidString, forKey: "selectedMemberID") }
        else { UserDefaults.standard.removeObject(forKey: "selectedMemberID") }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(household) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }

    public func renameHousehold(to name: String) { household.name = name; save() }
    @discardableResult
    public func addMember(named name: String) -> HouseholdMember {
        let member = HouseholdMember(name: name); household.members.append(member); save()
        if selectedMemberID == nil { selectMember(id: member.id) }
        return member
    }
    public func renameMember(id: UUID, to name: String) {
        guard let index = household.members.firstIndex(where: { $0.id == id }) else { return }
        household.members[index].name = name; save()
    }
    public func removeMember(id: UUID) { household.members.removeAll { $0.id == id }; save() }
}
#endif
