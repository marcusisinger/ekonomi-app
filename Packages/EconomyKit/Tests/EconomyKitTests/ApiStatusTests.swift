import XCTest
import Foundation
@testable import EconomyKit

final class ApiStatusTests: XCTestCase {
    func testConsentOverridesCachedStatus() {
        let id = UUID().uuidString
        let defaults = UserDefaults.standard
        defer {
            for suffix in ["try", "ok", "lastok"] {
                defaults.removeObject(forKey: "apistatus.\(id).\(suffix)")
            }
        }

        ApiStatus.record(id, ok: true, date: Date())
        XCTAssertEqual(ApiStatus.state(id, sharingAllowed: false), .unknown)
        XCTAssertEqual(ApiStatus.state(id, sharingAllowed: true), .reachable)

        ApiStatus.record(id, ok: false, date: Date())
        XCTAssertEqual(ApiStatus.state(id, sharingAllowed: false), .unknown)
        XCTAssertEqual(ApiStatus.state(id, sharingAllowed: true), .failed)

        let untestedID = UUID().uuidString
        XCTAssertEqual(ApiStatus.state(untestedID, sharingAllowed: true), .notTested)
    }
}
