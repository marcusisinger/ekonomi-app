import XCTest

final class RiksdalerSettingsDetailTests: XCTestCase {
    func testHouseholdDetailOpens() {
        let app = launchSettings()
        tapSettingsRow("settings.householdRow", in: app)

        let deleteButton = app.buttons["household.deleteButton"]
        XCTAssertTrue(deleteButton.waitForExistence(timeout: 15))
    }

    func testTaxDetailOpens() {
        let app = launchSettings()
        tapSettingsRow("settings.taxRow", in: app)

        let clearCache = app.buttons["settings.clearTaxCache"]
        XCTAssertTrue(clearCache.waitForExistence(timeout: 15))
    }

    func testApiDetailOpens() {
        let app = launchSettings()
        tapSettingsRow("settings.apiRow", in: app)
        tapSettingsRow("api-row-skatteverket", in: app)

        let testButton = app.buttons["api.testButton"]
        XCTAssertTrue(testButton.waitForExistence(timeout: 15))
    }

    private func launchSettings() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-EkReset", "-EkSkipOnboarding", "-EkSeed", "-EkPro", "-EkTab", "4",
        ]
        app.launch()
        return app
    }

    private func tapSettingsRow(_ identifier: String, in app: XCUIApplication) {
        var row = app.buttons[identifier]
        for _ in 0..<20 {
            if row.isHittable { break }
            app.swipeUp()
            row = app.buttons[identifier]
            _ = row.waitForExistence(timeout: 0.2)
        }
        XCTAssertTrue(row.waitForExistence(timeout: 15))
        XCTAssertTrue(row.isHittable)
        row.tap()
    }
}
