import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Tracks connectivity and last-fetch state of the external APIs the app queries
/// (Skatteverket tax tables, SCB statistics, Riksbank reference rate).
/// Feature code calls `record` after real fetches; the Settings screen reads it
/// back and can run a lightweight reachability probe via `probe`.
public enum ApiStatus {
    public static let skatteverket = "skatteverket"
    public static let scb = "scb"
    public static let riksbank = "riksbank"

    private static func key(_ id: String, _ suffix: String) -> String {
        "apistatus.\(id).\(suffix)"
    }

    /// Record the outcome of an API call. On success the last-success date is stored.
    public static func record(_ id: String, ok: Bool, date: Date = Date()) {
        let defaults = UserDefaults.standard
        defaults.set(date, forKey: key(id, "try"))
        defaults.set(ok, forKey: key(id, "ok"))
        if ok {
            defaults.set(date, forKey: key(id, "lastok"))
        }
    }

    /// Date of the last successful data fetch, or nil if there never was one.
    public static func lastSuccess(_ id: String) -> Date? {
        UserDefaults.standard.object(forKey: key(id, "lastok")) as? Date
    }

    /// Whether the most recent call (fetch or probe) succeeded.
    public static func isOk(_ id: String) -> Bool {
        UserDefaults.standard.bool(forKey: key(id, "ok"))
    }

    /// Lightweight reachability probe used by the Settings screen.
    /// Any HTTP response counts as reachable; a thrown error does not.
    @discardableResult
    public static func probe(_ id: String, urlString: String) async -> Bool {
        guard let url = URL(string: urlString) else {
            record(id, ok: false)
            return false
        }
        do {
            let (_, response) = try await URLSession.shared.data(from: url)
            let ok = (response as? HTTPURLResponse) != nil
            record(id, ok: ok)
            return ok
        } catch {
            record(id, ok: false)
            return false
        }
    }
}

#if canImport(SwiftUI)
import SwiftUI

/// Lets any feature view ask the app shell (which owns the Settings screen)
/// to present it — same pattern as the cross-tab `tabRequest` on EconomyStore.
public final class SettingsRequester: ObservableObject {
    public static let shared = SettingsRequester()

    @Published public var show = false

    private init() {}

    public func request() {
        DispatchQueue.main.async { self.show = true }
    }

    /// Binding for `.sheet(isPresented:)` that allows dismissal.
    public var binding: Binding<Bool> {
        Binding(get: { self.show }, set: { self.show = $0 })
    }
}
#endif