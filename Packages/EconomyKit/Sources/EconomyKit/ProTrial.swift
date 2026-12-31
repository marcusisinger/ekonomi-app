import Foundation

/// Date calculations for the free 7-day Pro trial.
///
/// The trial starts only after the user purchases the free, non-consumable
/// "7-day Trial" IAP. StoreKit's verified transaction purchase date is the
/// receipt-based source of truth; UserDefaults is only a local cache so the
/// paywall can show the remaining time immediately after a purchase.
public enum ProTrial {
    public static let duration: TimeInterval = 7 * 24 * 60 * 60

    public static func isActive(startDate: Date?, now: Date = Date()) -> Bool {
        guard let startDate else { return false }
        return now.timeIntervalSince(startDate) < duration
    }

    /// Days left in the trial, 0 when expired or never started.
    public static func daysRemaining(startDate: Date?, now: Date = Date()) -> Int {
        guard let startDate else { return 0 }
        let remaining = duration - now.timeIntervalSince(startDate)
        return remaining > 0 ? Int(ceil(remaining / (24 * 60 * 60))) : 0
    }
}
