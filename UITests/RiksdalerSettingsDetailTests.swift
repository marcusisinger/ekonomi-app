import XCTest

final class RiksdalerSettingsDetailTests: XCTestCase {
    func testHomeDisplayTogglesPersist() {
        let app = launchSettings()
        let round = app.switches["settings.roundHomeAmounts"]
        XCTAssertTrue(round.waitForExistence(timeout: 15))
        XCTAssertTrue(round.isHittable)
        XCTAssertEqual(UserDefaults.standard.object(forKey: "roundHomeAmounts") as? Bool, true)
        XCTAssertEqual(UserDefaults.standard.object(forKey: "abbreviateHomeAmounts") as? Bool, nil)
        round.tap()
        wait(for: [XCTestExpectation(description: "round preference saved")], timeout: 2)
        XCTAssertEqual(UserDefaults.standard.bool(forKey: "roundHomeAmounts"), false)

        let abbreviate = app.switches["settings.abbreviateHomeAmounts"]
        XCTAssertTrue(abbreviate.waitForExistence(timeout: 5))
        XCTAssertTrue(abbreviate.isHittable)
        abbreviate.tap()
        wait(for: [XCTestExpectation(description: "abbreviation preference saved")], timeout: 2)
        XCTAssertEqual(UserDefaults.standard.bool(forKey: "abbreviateHomeAmounts"), true)

        app.terminate()
        UserDefaults.standard.set(true, forKey: "roundHomeAmounts")
        UserDefaults.standard.set(true, forKey: "abbreviateHomeAmounts")
        let restored = launchSettings()
        XCTAssertTrue(restored.switches["settings.roundHomeAmounts"].waitForExistence(timeout: 15))
        XCTAssertTrue(restored.switches["settings.abbreviateHomeAmounts"].waitForExistence(timeout: 5))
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
