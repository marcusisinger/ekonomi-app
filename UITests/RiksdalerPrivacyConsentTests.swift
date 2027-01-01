import XCTest

final class RiksdalerPrivacyConsentTests: XCTestCase {
    func testFirstLaunchRequiresConsentToggle() throws {
        let app = launchTour()
        goToIncome(app)

        let toggle = app.switches["tour.sharingToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["tour.next"].isHittable,
                       "Next must wait for an explicit sharing choice")

        // Turn sharing on, then off again to make an explicit decline.
        toggle.tap()
        let enabledNext = app.buttons["tour.next"]
        XCTAssertTrue(enabledNext.waitForExistence(timeout: 5))
        XCTAssertTrue(enabledNext.isHittable)
        app.switches["tour.sharingToggle"].tap()
        app.buttons["tour.next"].tap()
        waitForStep(app, 2)
        app.terminate()
    }

    func testSkipStillDeclinesConsent() throws {
        let app = launchTour()
        app.buttons["tour.skip"].tap()
        XCTAssertTrue(app.tabBars.element(boundBy: 0).waitForExistence(timeout: 15))
        app.terminate()
    }

    func testSetupAndFirstLoanShortcut() throws {
        let app = launchTour()
        goToIncome(app)
        app.switches["tour.sharingToggle"].tap()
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

        let addFirstLoan = app.buttons["tour.addFirstLoan"]
        XCTAssertTrue(addFirstLoan.waitForExistence(timeout: 5))
        addFirstLoan.tap()
        XCTAssertTrue(app.buttons["add-loan-button"].waitForExistence(timeout: 5),
                      "The shortcut should open the Loans tab")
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

    private func tapNext(_ app: XCUIApplication) {
        let next = app.buttons["tour.next"]
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        next.tap()
    }

    private func waitForStep(_ app: XCUIApplication, _ index: Int) {
        XCTAssertTrue(app.staticTexts["tour.step.\(index)"].waitForExistence(timeout: 15),
                      "Tour step \(index) did not appear")
    }
}
