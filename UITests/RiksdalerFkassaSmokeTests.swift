import XCTest

/// Smoke test for the föräldrapenning (Fkassa) view: the navigation
/// title is a large title, and tapping a calendar day cycles its coverage.
final class RiksdalerFkassaSmokeTests: XCTestCase {

    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = true
        app = XCUIApplication()
        app.launchArguments = ["-EkReset", "-EkSkipOnboarding", "-EkSeed", "-EkPro"]
        app.launch()
        XCTAssertTrue(app.tabBars.element(boundBy: 0).waitForExistence(timeout: 15))
    }

    override func tearDown() {
        app.terminate()
        app = nil
    }

    private func snap(_ name: String) {
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.lifetime = .keepAlways
        attachment.name = name
        add(attachment)
    }

    /// Taps the Inkomst/Income tab and switches to föräldrapenning.
    private func openParentalLeave() throws {
        let incomeTab = app.tabBars.buttons["Inkomst"].exists
            ? app.tabBars.buttons["Inkomst"]
            : app.tabBars.buttons["Income"]
        XCTAssertTrue(incomeTab.waitForExistence(timeout: 10), "Income tab missing")
        incomeTab.tap()
        sleep(1)

        // The income type is a menu in the top bar now; open it first,
        // then tap the parental-leave option.
        let menu = app.buttons["income-type-menu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 10), "income-type menu missing")
        menu.tap()
        sleep(1)
        let parental = app.buttons["Föräldrapenning"].exists
            ? app.buttons["Föräldrapenning"]
            : app.buttons["Parental leave"]
        XCTAssertTrue(parental.waitForExistence(timeout: 10), "parental-leave option missing")
        parental.tap()
        sleep(2)
    }

    func testFkassaLargeTitleAndDayTapCycles() throws {
        try openParentalLeave()

        // -EkPro unlocks the Pro calendar for this demo/smoke-test launch.
        // Both Income segments use the same large navigation title below
        // the toolbar; the tab bar also has an Income label.
        let title = app.staticTexts["Inkomst"].exists
            ? app.staticTexts["Inkomst"]
            : app.staticTexts["Income"]
        XCTAssertTrue(title.waitForExistence(timeout: 10), "navigation title missing")
        XCTAssertGreaterThan(title.frame.minY, 100,
                             "title should be a large title below the toolbar, got frame \(title.frame)")
        snap("fkassa-large-title")

        // Clear the month first so the starting state is empty,
        // regardless of what a previous test run left behind.
        let clear = app.buttons["calendar-clear-month"]
        XCTAssertTrue(clear.waitForExistence(timeout: 10), "calendar clear button missing")
        clear.tap()
        // Clear asks for confirmation first. The dialog presents as a
        // sheet, and its button appears twice in the full buttons query,
        // so scope to the sheet and take the first match.
        let confirm = app.sheets.buttons["calendar-clear-confirm"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "clear confirmation dialog missing")
        confirm.tap()
        sleep(1)

        // Tapping a day cycles it: empty → 100%.
        let first = app.staticTexts["calendar-day-1"]
        XCTAssertTrue(first.waitForExistence(timeout: 10), "day 1 cell missing")
        first.tap()
        sleep(1)
        XCTAssertEqual(first.value as? String ?? "", "100",
                       "tapping day 1 should set it to 100%")
        snap("fkassa-day-tap")
    }
}
