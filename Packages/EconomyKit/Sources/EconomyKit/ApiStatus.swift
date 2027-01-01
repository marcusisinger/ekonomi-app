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
    public static let didChangeNotification = Notification.Name("EkApiStatusDidChange")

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
        NotificationCenter.default.post(name: didChangeNotification, object: nil)
    }

    /// Date of the last successful data fetch, or nil if there never was one.
    public static func lastSuccess(_ id: String) -> Date? {
        UserDefaults.standard.object(forKey: key(id, "lastok")) as? Date
    }

    /// Whether the most recent call (fetch or probe) succeeded.
    public static func isOk(_ id: String) -> Bool {
        UserDefaults.standard.bool(forKey: key(id, "ok"))
    }

    /// What the Settings UI should show. Without reference-data consent the
    /// cached result is not a meaningful current status, even after success.
    public enum State: Equatable {
        case unknown
        case reachable
        case failed
        case notTested
    }

    public static func state(_ id: String, sharingAllowed: Bool) -> State {
        guard sharingAllowed else { return .unknown }
        if isOk(id) { return .reachable }
        if lastSuccess(id) != nil { return .failed }
        return .notTested
    }

    /// Lightweight reachability probe used by the Settings screen. It follows
    /// the same reference-data consent gate as real data fetches, and only a
    /// successful HTTP status counts as reachable.
    @discardableResult
    public static func probe(_ id: String, urlString: String) async -> Bool {
        guard ReferenceDataSharing.allowsReferenceDataRequests else {
            record(id, ok: false)
            return false
        }
        guard let url = URL(string: urlString) else {
            record(id, ok: false)
            return false
        }
        do {
            let (_, response) = try await URLSession.shared.data(from: url)
            let ok = (response as? HTTPURLResponse).map {
                (200..<400).contains($0.statusCode)
            } ?? false
            record(id, ok: ok)
            return ok
        } catch {
            record(id, ok: false)
            return false
        }
    }
}
