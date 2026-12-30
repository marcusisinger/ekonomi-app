import XCTest

final class RiksdalerAppIconTests: XCTestCase {
    func testProIconPackCanBeChanged() {
        let app = XCUIApplication()
        app.launchArguments = [
            "-EkReset", "-EkSkipOnboarding", "-EkSeed", "-EkPro", "-EkTab", "4",
        ]
        app.launch()

        // Re-query fresh elements: sheets and system alerts can invalidate old frames.
        let lato = app.buttons["app-icon-AppIcon-Lato"]
        XCTAssertTrue(lato.waitForExistence(timeout: 15))
        lato.tap()
        dismissIconAlert(in: app)

        let card = app.buttons["app-icon-AppIcon-Card"]
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        card.tap()
        dismissIconAlert(in: app)
    }

    private func dismissIconAlert(in app: XCUIApplication) {
        let alert = app.alerts.firstMatch
        if alert.waitForExistence(timeout: 2) {
            alert.buttons.element(boundBy: 0).tap()
        }
    }
}
