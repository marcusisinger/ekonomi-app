import XCTest
@testable import EconomyKit

final class AppIconStyleTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        suiteName = "AppIconStyleTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    func testAssetNamesAndPrimaryIconContract() {
        XCTAssertEqual(AppIconStyle.allCases.map(\.rawValue), [
            "AppIcon", "AppIcon-Lato", "AppIcon-Flat",
            "AppIcon-Ocean", "AppIcon-Bill", "AppIcon-Card",
        ])
        XCTAssertNil(AppIconStyle.bookman.alternateIconName)
        XCTAssertEqual(AppIconStyle.lato.alternateIconName, "AppIcon-Lato")
        XCTAssertFalse(AppIconStyle.bookman.isProOnly)
        XCTAssertTrue(AppIconStyle.card.isProOnly)
    }

    func testSavedStylePersistsForPro() {
        AppIconStyle.bill.save(in: defaults)
        XCTAssertEqual(AppIconStyle.saved(in: defaults, isPro: true), .bill)
        XCTAssertEqual(AppIconStyle.saved(in: defaults, isPro: false), .bookman)
    }

    func testMissingOrInvalidSavedStyleFallsBackToBookman() {
        XCTAssertEqual(AppIconStyle.saved(in: defaults, isPro: true), .bookman)
        defaults.set("Not-An-Icon", forKey: AppIconStyle.persistenceKey)
        XCTAssertEqual(AppIconStyle.saved(in: defaults, isPro: true), .bookman)
    }
}
