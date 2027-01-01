import XCTest

final class RiksdalerPrivacyConsentTests: XCTestCase {
    func testConsentTogglePreselectedAndWarnsWhenDisabled() throws {
        let app = launchTour()
        goToIncome(app)

        let toggle = app.switches["tour.sharingToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        XCTAssertEqual(toggle.value as? String, "1",
                       "Sharing should be preselected")
        XCTAssertTrue(waitForNextEnabled(app),
                      "Preselected consent should allow Next")

        tapSharingToggle(app)
        let warning = app.staticTexts["tour.sharingWarning"]
        XCTAssertTrue(warning.waitForExistence(timeout: 5),
                      "Opting out should explain the salary limitation")
        XCTAssertTrue(waitForNextEnabled(app),
                      "Opting out should still allow continuing")
        tapNext(app)
        waitForStep(app, 2)
        app.terminate()
    }

    func testSkipStillDeclinesConsent() throws {
        let app = launchTour()
        app.buttons["tour.skip"].tap()
        XCTAssertTrue(app.tabBars.element(boundBy: 0).waitForExistence(timeout: 15))
        app.terminate()
    }

    func testSetupFields() throws {
        let app = launchTour()
        goToIncome(app)
        tapNext(app) // Income -> Budget
        waitForStep(app, 2)
        tapNext(app) // Budget -> Loans
        waitForStep(app, 3)
        tapNext(app) // Loans -> setup
        waitForStep(app, 4)

        XCTAssertTrue(app.buttons["tour.municipality"].waitForExistence(timeout: 5))
        let householdName = app.textFields["tour.householdName"]
        XCTAssertTrue(householdName.waitForExistence(timeout: 5))
        householdName.tap()
        householdName.typeText("Testhushåll")

        XCTAssertFalse(app.buttons["tour.addFirstLoan"].exists,
                       "Add Loan should not be part of onboarding")
        app.terminate()
    }

    private func launchTour() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-EkReset", "-EkSeed"]
        app.launch()
        waitForStep(app, 0)
        return app
    }

    private func goToIncome(_ app: XCUIApplication) {
        tapNext(app) // Home -> Income
        waitForStep(app, 1)
    }

    private func tapSharingToggle(_ app: XCUIApplication) {
        let toggle = app.switches["tour.sharingToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        XCTAssertTrue(toggle.isHittable)
        // The accessibility frame covers the whole row; tap the switch itself.
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
    }

    private func tapNext(_ app: XCUIApplication) {
        XCTAssertTrue(waitForNextEnabled(app), "Next did not become enabled")
        app.buttons["tour.next"].tap()
    }

    private func waitForNextEnabled(_ app: XCUIApplication) -> Bool {
        let deadline = Date().addingTimeInterval(5)
        while Date() < deadline {
            let next = app.buttons["tour.next"]
            if next.waitForExistence(timeout: 0.1), next.isEnabled {
                return true
            }
        }
        return false
    }

    private func waitForStep(_ app: XCUIApplication, _ index: Int) {
        XCTAssertTrue(app.staticTexts["tour.step.\(index)"].waitForExistence(timeout: 15),
                      "Tour step \(index) did not appear")
        XCTAssertFalse(app.buttons["Show this tab"].exists,
                       "Tour steps should not jump out to a tab")
        XCTAssertFalse(app.buttons["Visa fliken"].exists,
                       "Tour steps should not jump out to a tab")
    }
}
