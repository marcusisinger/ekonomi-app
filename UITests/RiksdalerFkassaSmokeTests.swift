import XCTest

/// Smoke test for the föräldrapenning (Fkassa) view: the navigation
/// title is a large title (same as the salary view, so switching
/// segments does not jump), and tapping a calendar day cycles its
/// coverage.
final class RiksdalerFkassaSmokeTests: XCTestCase {

    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = true
        app = XCUIApplication()
        app.launchArguments = ["-EkSkipOnboarding", "-EkSeed"]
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

        let parental = app.buttons["Föräldrapenning"].exists
            ? app.buttons["Föräldrapenning"]
            : app.buttons["Parental leave"]
        XCTAssertTrue(parental.waitForExistence(timeout: 10), "parental-leave segment missing")
        parental.tap()
        sleep(2)
    }

    /// TEMPORARY debug: dump the nav-bar accessibility tree for both
    /// segments, to see why the large title does not paint.
    private func dumpTree(_ el: XCUIElement, _ indent: String) -> [String] {
        var lines = ["\(indent)\(el.elementType.rawValue) label=\(el.label.debugDescription) frame=\(el.frame)"]
        for child in el.children(matching: .any).allElementsBoundByIndex {
            lines += dumpTree(child, indent + "  ")
        }
        return lines
    }

    private func dumpNavBars(_ label: String) -> String {
        var lines = ["\(label):"]
        for bar in app.navigationBars.allElementsBoundByIndex {
            lines += dumpTree(bar, "  ")
        }
        return lines.joined(separator: "\n")
    }

    func testDumpNavBars() throws {
        let incomeTab = app.tabBars.buttons["Inkomst"].exists
            ? app.tabBars.buttons["Inkomst"]
            : app.tabBars.buttons["Income"]
        XCTAssertTrue(incomeTab.waitForExistence(timeout: 10))
        incomeTab.tap()
        sleep(2)
        let salaryDump = dumpNavBars("SALARY")
        let parental = app.buttons["Föräldrapenning"].exists
            ? app.buttons["Föräldrapenning"]
            : app.buttons["Parental leave"]
        XCTAssertTrue(parental.waitForExistence(timeout: 10))
        parental.tap()
        sleep(2)
        let parentalDump = dumpNavBars("PARENTAL")
        XCTFail("\(salaryDump)\n\(parentalDump)")
    }

    func testFkassaLargeTitleAndDayTapCycles() throws {
        try openParentalLeave()

        // Trial auto-starts on first launch, so the Pro calendar shows.
        // The title is a large title below the toolbar (y > 100), same
        // as the salary view — switching segments must not change the
        // nav-bar display mode.
        // Scope to the navigation bar: the tab bar also has an
        // "Income" label, which would match an unscoped query.
        let title = app.navigationBars.staticTexts["Inkomst"].exists
            ? app.navigationBars.staticTexts["Inkomst"]
            : app.navigationBars.staticTexts["Income"]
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
