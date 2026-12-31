import Foundation

/// Consent for sending municipality/year parameters to public reference-data
/// APIs. Household financial data itself is always kept on the device.
public enum ReferenceDataSharing: String {
    case undecided
    case allowed
    case declined

    public static let storageKey = "referenceDataSharing"

    public static var current: ReferenceDataSharing {
        ReferenceDataSharing(rawValue: UserDefaults.standard.string(forKey: storageKey) ?? "") ?? .undecided
    }

    public static var allowsReferenceDataRequests: Bool {
        current == .allowed
    }

    public static func set(_ choice: ReferenceDataSharing) {
        UserDefaults.standard.set(choice.rawValue, forKey: storageKey)
    }
}
