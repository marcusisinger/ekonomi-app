import Foundation

/// Determines whether a dismissed tip is allowed to appear again.
/// A zero dismissal timestamp means the tip has never been dismissed.
public enum TipSchedule {
    /// Thirty days keeps a dismissed tip quiet without hiding it forever.
    public static let defaultCooldown: TimeInterval = 30 * 24 * 60 * 60

    public static func shouldShow(
        dismissedAt: Double,
        now: Double = Date().timeIntervalSince1970,
        cooldown: TimeInterval = defaultCooldown
    ) -> Bool {
        guard dismissedAt > 0 else { return true }
        guard cooldown > 0 else { return true }
        return now - dismissedAt >= cooldown
    }
}
