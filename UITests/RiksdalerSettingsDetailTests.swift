import XCTest

final class RiksdalerSettingsDetailTests: XCTestCase {
    func testHomeDisplayTogglesPersist() {
        let app = launchSettings()
        let round = app.switches["settings.roundHomeAmounts"]
        XCTAssertTrue(round.waitForExistence(timeout: 15))
        XCTAssertTrue(round.isHittable)
        let initiallyOn = round.value as? String == "1"
        round.tap()
        XCTAssertTrue(app.switches["settings.roundHomeAmounts"].waitForExistence(timeout: 5))
        XCTAssertNotEqual(app.switches["settings.roundHomeAmounts"].value as? String == "1", initiallyOn)

        let abbreviate = app.switches["settings.abbreviateHomeAmounts"]
        XCTAssertTrue(abbreviate.waitForExistence(timeout: 5))
        XCTAssertTrue(abbreviate.isHittable)
        XCTAssertEqual(abbreviate.value as? String, "0")
        abbreviate.tap()
        XCTAssertEqual(app.switches["settings.abbreviateHomeAmounts"].value as? String, "1")

        app.terminate()
        let restored = launchSettings()
        XCTAssertEqual(restored.switches["settings.roundHomeAmounts"].value as? String == "1", !initiallyOn)
        XCTAssertEqual(restored.switches["settings.abbreviateHomeAmounts"].value as? String, "1")
        restored.terminate()
    }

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
