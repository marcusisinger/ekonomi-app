import XCTest

/// Temporary verification: Fyll månad with only 5 budget days left must
/// fill what fits and show the "not enough days" notice (previously it
/// silently discarded the whole fill).
final class RiksdalerFillNoticeTempTests: XCTestCase {

    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = true
        app = XCUIApplication()
        app.launchArguments = ["-EkSkipOnboarding", "-EkSeed", "-plannedDays", "2025-01-01:100,2025-01-02:100,2025-01-03:100,2025-01-04:100,2025-01-05:100,2025-01-06:100,2025-01-07:100,2025-01-08:100,2025-01-09:100,2025-01-10:100,2025-01-11:100,2025-01-12:100,2025-01-13:100,2025-01-14:100,2025-01-15:100,2025-01-16:100,2025-01-17:100,2025-01-18:100,2025-01-19:100,2025-01-20:100,2025-01-21:100,2025-01-22:100,2025-01-23:100,2025-01-24:100,2025-01-25:100,2025-01-26:100,2025-01-27:100,2025-01-28:100,2025-01-29:100,2025-01-30:100,2025-01-31:100,2025-02-01:100,2025-02-02:100,2025-02-03:100,2025-02-04:100,2025-02-05:100,2025-02-06:100,2025-02-07:100,2025-02-08:100,2025-02-09:100,2025-02-10:100,2025-02-11:100,2025-02-12:100,2025-02-13:100,2025-02-14:100,2025-02-15:100,2025-02-16:100,2025-02-17:100,2025-02-18:100,2025-02-19:100,2025-02-20:100,2025-02-21:100,2025-02-22:100,2025-02-23:100,2025-02-24:100,2025-02-25:100,2025-02-26:100,2025-02-27:100,2025-02-28:100,2025-03-01:100,2025-03-02:100,2025-03-03:100,2025-03-04:100,2025-03-05:100,2025-03-06:100,2025-03-07:100,2025-03-08:100,2025-03-09:100,2025-03-10:100,2025-03-11:100,2025-03-12:100,2025-03-13:100,2025-03-14:100,2025-03-15:100,2025-03-16:100,2025-03-17:100,2025-03-18:100,2025-03-19:100,2025-03-20:100,2025-03-21:100,2025-03-22:100,2025-03-23:100,2025-03-24:100,2025-03-25:100,2025-03-26:100,2025-03-27:100,2025-03-28:100,2025-03-29:100,2025-03-30:100,2025-03-31:100,2025-04-01:100,2025-04-02:100,2025-04-03:100,2025-04-04:100,2025-04-05:100,2025-04-06:100,2025-04-07:100,2025-04-08:100,2025-04-09:100,2025-04-10:100,2025-04-11:100,2025-04-12:100,2025-04-13:100,2025-04-14:100,2025-04-15:100,2025-04-16:100,2025-04-17:100,2025-04-18:100,2025-04-19:100,2025-04-20:100,2025-04-21:100,2025-04-22:100,2025-04-23:100,2025-04-24:100,2025-04-25:100,2025-04-26:100,2025-04-27:100,2025-04-28:100,2025-04-29:100,2025-04-30:100,2025-05-01:100,2025-05-02:100,2025-05-03:100,2025-05-04:100,2025-05-05:100,2025-05-06:100,2025-05-07:100,2025-05-08:100,2025-05-09:100,2025-05-10:100,2025-05-11:100,2025-05-12:100,2025-05-13:100,2025-05-14:100,2025-05-15:100,2025-05-16:100,2025-05-17:100,2025-05-18:100,2025-05-19:100,2025-05-20:100,2025-05-21:100,2025-05-22:100,2025-05-23:100,2025-05-24:100,2025-05-25:100,2025-05-26:100,2025-05-27:100,2025-05-28:100,2025-05-29:100,2025-05-30:100,2025-05-31:100,2025-06-01:100,2025-06-02:100,2025-06-03:100,2025-06-04:100,2025-06-05:100,2025-06-06:100,2025-06-07:100,2025-06-08:100,2025-06-09:100,2025-06-10:100,2025-06-11:100,2025-06-12:100,2025-06-13:100,2025-06-14:100,2025-06-15:100,2025-06-16:100,2025-06-17:100,2025-06-18:100,2025-06-19:100,2025-06-20:100,2025-06-21:100,2025-06-22:100,2025-06-23:100,2025-06-24:100,2025-06-25:100,2025-06-26:100,2025-06-27:100,2025-06-28:100,2025-06-29:100,2025-06-30:100,2025-07-01:100,2025-07-02:100,2025-07-03:100,2025-07-04:100,2025-07-05:100,2025-07-06:100,2025-07-07:100,2025-07-08:100,2025-07-09:100
remaining budget: 5"]
        app.launch()
        XCTAssertTrue(app.tabBars.element(boundBy: 0).waitForExistence(timeout: 15))
    }

    override func tearDown() {
        app.terminate()
        app = nil
    }

    func testFillMonthWithAlmostExhaustedBudget() throws {
        let incomeTab = app.tabBars.buttons["Inkomst"].exists
            ? app.tabBars.buttons["Inkomst"]
            : app.tabBars.buttons["Income"]
        XCTAssertTrue(incomeTab.waitForExistence(timeout: 10))
        incomeTab.tap()
        sleep(1)
        let parental = app.buttons["Föräldrapenning"].exists
            ? app.buttons["Föräldrapenning"]
            : app.buttons["Parental leave"]
        XCTAssertTrue(parental.waitForExistence(timeout: 10))
        parental.tap()
        sleep(2)

        // Pick the weekday pattern, then fill the month.
        let patternBtn = app.buttons["Mönster"].exists
            ? app.buttons["Mönster"]
            : app.buttons["Pattern"]
        XCTAssertTrue(patternBtn.waitForExistence(timeout: 10), "pattern menu missing")
        patternBtn.tap()
        sleep(1)
        let weekdays = app.buttons["Vardagar (mån–fre)"].exists
            ? app.buttons["Vardagar (mån–fre)"]
            : app.buttons["Weekdays (Mon–Fri)"]
        XCTAssertTrue(weekdays.waitForExistence(timeout: 5), "weekdays option missing")
        weekdays.tap()
        sleep(1)

        let fill = app.buttons["Fyll månad"].exists
            ? app.buttons["Fyll månad"]
            : app.buttons["Fill month"]
        XCTAssertTrue(fill.waitForExistence(timeout: 10), "fill button missing")
        XCTAssertFalse(fill.isEnabled == false, "fill button should be enabled with a pattern")
        fill.tap()
        sleep(1)

        let notice = app.staticTexts["calendar-fill-notice"]
        XCTAssertTrue(notice.waitForExistence(timeout: 5),
                      "expected the not-enough-days notice after filling with 5 days left")
        let shot = XCUIScreen.main.screenshot()
        let att = XCTAttachment(screenshot: shot)
        att.lifetime = .keepAlways
        att.name = "fill-notice"
        add(att)
    }
}
