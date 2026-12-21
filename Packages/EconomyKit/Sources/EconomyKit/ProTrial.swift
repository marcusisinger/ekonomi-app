import Foundation

/// Pro entitlement logic that needs no StoreKit/Combine, so it can be
/// unit-tested on Linux. `StoreManager` wraps this with purchase handling.
///
/// One-time purchase + a 7-day in-app trial from first launch. StoreKit has
/// no free trials for one-time purchases, so the trial is tracked locally
/// (UserDefaults); it can be reset by reinstalling — acceptable here.
public enum ProTrial {
    public static let duration: TimeInterval = 7 * 24 * 60 * 60

    private static let trialStartKey = "proTrialStart"
    private static let debugProKey = "debugPro"

    /// Starts the trial on first launch; a no-op afterwards.
    public static func startIfNeeded(in defaults: UserDefaults) {
        if defaults.object(forKey: trialStartKey) == nil {
            defaults.set(Date(), forKey: trialStartKey)
        }
    }

    public static func isActive(in defaults: UserDefaults, now: Date = Date()) -> Bool {
        guard let start = defaults.object(forKey: trialStartKey) as? Date else { return false }
        return now.timeIntervalSince(start) < duration
    }

    /// Days left in the trial, 0 when expired or never started.
    public static func daysRemaining(in defaults: UserDefaults, now: Date = Date()) -> Int {
        guard let start = defaults.object(forKey: trialStartKey) as? Date else { return 0 }
        let remaining = duration - now.timeIntervalSince(start)
        return remaining > 0 ? Int(ceil(remaining / (24 * 60 * 60))) : 0
    }

    #if DEBUG
    public static var debugPro: Bool {
        get { UserDefaults.standard.bool(forKey: debugProKey) }
        set { UserDefaults.standard.set(newValue, forKey: debugProKey) }
    }
    #endif

    /// Test-only: forget the trial start.
    static func reset(in defaults: UserDefaults) {
        defaults.removeObject(forKey: trialStartKey)
    }
}
