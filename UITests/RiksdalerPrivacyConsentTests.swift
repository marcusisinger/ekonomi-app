import XCTest

final class RiksdalerPrivacyConsentTests: XCTestCase {
    func testFirstLaunchRequiresConsentAndCanDecline() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-EkReset", "-EkSeed"]
        app.launch()

        XCTAssertTrue(app.buttons["tour.sharingDeclined"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["tour.sharingAllowed"].isHittable)
        app.buttons["tour.sharingDeclined"].tap()
        app.buttons["tour.next"].tap()

        // The first tour step is complete; skipping is a separate consent-safe path.
        app.terminate()

        let second = XCUIApplication()
        second.launchArguments = ["-EkReset", "-EkSeed"]
        second.launch()
        XCTAssertTrue(second.buttons["tour.sharingDeclined"].waitForExistence(timeout: 15))
        second.buttons["tour.skip"].tap()
        XCTAssertTrue(second.tabBars.element(boundBy: 0).waitForExistence(timeout: 15))
        second.terminate()
    }
}
