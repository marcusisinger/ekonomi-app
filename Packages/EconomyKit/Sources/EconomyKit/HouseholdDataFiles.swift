import Foundation

/// File locations for the per-household data files (budget categories and
/// loans). Before household partitioning these lived in one global
/// `categories.data` / `loans.data`; each household now gets its own
/// `categories-<id>.data` / `loans-<id>.data`, so switching households in
/// Settings swaps the budget and loans shown.
///
/// Pure Foundation and directory-parameterised so the migration/copy/delete
/// behaviour can be unit-tested without touching the real Documents folder.
public enum HouseholdDataFiles {

    public enum Kind: Sendable {
        case categories
        case loans
    }

    /// The file name for a kind, optionally scoped to one household.
    /// A nil household id reproduces the legacy global file name.
    public static func fileName(kind: Kind, householdID: UUID?) -> String {
        let base = kind == .categories ? "categories" : "loans"
        guard let householdID else { return "\(base).data" }
        return "\(base)-\(householdID.uuidString).data"
    }

    public static func url(in directory: URL, kind: Kind, householdID: UUID?) -> URL {
        directory.appendingPathComponent(fileName(kind: kind, householdID: householdID))
    }

    public static var documentDirectory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    /// Claims the legacy global file for one household: if the household's own
    /// file does not exist yet but the legacy file does, move it over. The
    /// first household to load after the upgrade therefore keeps the user's
    /// real data, and later households start from their own (empty) files.
    /// No-op when the household file already exists or there is no legacy file.
    public static func migrateLegacyIfNeeded(kind: Kind, householdID: UUID, in directory: URL) {
        let fm = FileManager.default
        let destination = url(in: directory, kind: kind, householdID: householdID)
        let legacy = url(in: directory, kind: kind, householdID: nil)
        guard !fm.fileExists(atPath: destination.path),
              fm.fileExists(atPath: legacy.path) else { return }
        do {
            try fm.copyItem(at: legacy, to: destination)
            // Only remove the legacy file once the copy succeeded, so a
            // failed copy never loses the user's data.
            try? fm.removeItem(at: legacy)
        } catch {
            // Leave the legacy file in place; a later load retries.
        }
    }

    /// Moves a corrupt data file aside so a later save cannot overwrite it.
    /// The returned URL points to the preserved copy.
    public static func preserveCorruptFile(at url: URL) throws -> URL {
        let backup = url.appendingPathExtension("corrupt-\(UUID().uuidString)")
        try FileManager.default.moveItem(at: url, to: backup)
        return backup
    }

    /// Deletes every per-household and legacy data file (categories/loans).
    /// DEBUG-only reset hook for UI tests and screenshots: persisted
    /// CategoryData survives between test launches otherwise, so loan
    /// links made by one run disable the same loans in the next run.
    public static func deleteAllData(in directory: URL = documentDirectory) {
        let fm = FileManager.default
        guard let entries = try? fm.contentsOfDirectory(atPath: directory.path) else { return }
        for name in entries where name.hasSuffix(".data")
            && (name.hasPrefix("categories") || name.hasPrefix("loans")) {
            try? fm.removeItem(at: directory.appendingPathComponent(name))
        }
    }

    /// Copies both data files from one household to another (the "start from a
    /// copy" option when creating a household). Files that do not exist on the
    /// source are skipped. Returns true if at least one file was copied.
    ///
    /// Each destination is written atomically. In particular, an existing
    /// destination is not removed before the source has been read and written,
    /// so a failed copy leaves the old destination available. Errors are thrown
    /// instead of being hidden from the caller.
    @discardableResult
    public static func copyHouseholdData(from sourceID: UUID, to destinationID: UUID, in directory: URL) throws -> Bool {
        let fm = FileManager.default
        var copiedAny = false
        for kind in [Kind.categories, Kind.loans] {
            let source = url(in: directory, kind: kind, householdID: sourceID)
            let destination = url(in: directory, kind: kind, householdID: destinationID)
            guard fm.fileExists(atPath: source.path) else { continue }
            let data = try Data(contentsOf: source)
            try data.write(to: destination, options: .atomic)
            copiedAny = true
        }
        return copiedAny
    }

    /// Deletes both data files for a household. Used when a household is
    /// removed from Settings, so its budget/loans do not linger on disk.
    /// Missing files are skipped; deletion errors are thrown so Settings can
    /// keep the household and tell the user instead of silently continuing.
    public static func deleteHouseholdData(householdID: UUID, in directory: URL) throws {
        let fm = FileManager.default
        for kind in [Kind.categories, Kind.loans] {
            let file = url(in: directory, kind: kind, householdID: householdID)
            guard fm.fileExists(atPath: file.path) else { continue }
            try fm.removeItem(at: file)
        }
    }
}
