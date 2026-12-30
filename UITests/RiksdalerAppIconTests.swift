import XCTest

final class RiksdalerAppIconTests: XCTestCase {
    func testProIconPackCanBeChanged() {
        let app = XCUIApplication()
        app.launchArguments = [
            "-EkReset", "-EkSkipOnboarding", "-EkSeed", "-EkPro", "-EkTab", "4",
        ]
        app.launch()

        // Open the GitHub-style list from the single Settings row. The row is
        // now near About, so scroll the list and re-query while it animates.
        var row = app.buttons["settings.appIconRow"]
        for _ in 0..<20 {
            if row.isHittable { break }
            app.swipeUp()
            row = app.buttons["settings.appIconRow"]
            _ = row.waitForExistence(timeout: 0.2)
        }
        XCTAssertTrue(row.waitForExistence(timeout: 15))
        XCTAssertTrue(row.isHittable)
        row.tap()

        // Re-query fresh elements: navigation and system alerts invalidate old frames.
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
