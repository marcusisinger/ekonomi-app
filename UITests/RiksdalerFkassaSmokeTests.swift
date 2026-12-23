import XCTest

/// Smoke test for the föräldrapenning (Fkassa) view: the navigation
/// title sits inline in the top bar (only in this view), and tapping a
/// calendar day cycles its coverage.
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

    func testDebugDumpAfterClearTap() throws {
        try openParentalLeave()
        let clear = app.buttons["calendar-clear-month"]
        XCTAssertTrue(clear.waitForExistence(timeout: 10), "calendar clear button missing")
        clear.tap()
        sleep(2)
        var found: [String] = []
        for el in app.descendants(matching: .any).allElementsBoundByIndex {
            let label = el.label
            let ident = el.identifier
            if ["Rensa", "Clear", "Avbryt", "Cancel", "calendar-clear-confirm"].contains(where: { label.contains($0) || ident.contains($0) }) {
                found.append("\(el.elementType.rawValue) label=\(label.debugDescription) ident=\(ident.debugDescription) enabled=\(el.isEnabled)")
            }
        }
        XCTFail("DEBUG-DUMP alerts=\(app.alerts.count) sheets=\(app.sheets.count) windows=\(app.windows.count)\n" + found.joined(separator: "\n"))
    }

    func testFkassaTitleInlineAndDayTapCycles() throws {
        try openParentalLeave()

        // Trial auto-starts on first launch, so the Pro calendar shows.
        // The title is inline in the top bar (y < 100), next to the
        // member picker, rather than a large-title block below it.
        let title = app.staticTexts["Inkomst"].exists
            ? app.staticTexts["Inkomst"]
            : app.staticTexts["Income"]
        XCTAssertTrue(title.waitForExistence(timeout: 10), "navigation title missing")
        XCTAssertLessThan(title.frame.minY, 100,
                          "title should sit in the top bar, got frame \(title.frame)")

        // Clear the month first so the starting state is empty,
        // regardless of what a previous test run left behind.
        let clear = app.buttons["calendar-clear-month"]
        XCTAssertTrue(clear.waitForExistence(timeout: 10), "calendar clear button missing")
        clear.tap()
        // Clear asks for confirmation first. Scope to the alert: the
        // dialog button also appears twice in the full buttons query.
        let confirm = app.alerts.buttons["calendar-clear-confirm"].firstMatch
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
        snap("fkassa-title-inline-day-tap")
    }
}
