import XCTest

/// Smoke test for the loan year-card interest rates and the loan editor's
/// start-month picker. Launches with the demo seed (Bostadslån at 2.9 %),
/// checks the first year card shows "2.90 %", then opens the editor and
/// checks the "Start month" picker is present.
final class RiksdalerLoanSmokeTests: XCTestCase {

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
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.lifetime = .keepAlways
        attachment.name = name
        add(attachment)
    }

    func testLoanYearCardsShowRateAndEditorHasStartMonth() throws {
        let loansTab = app.tabBars.buttons["Lån"].exists
            ? app.tabBars.buttons["Lån"]
            : app.tabBars.buttons["Loans"]
        XCTAssertTrue(loansTab.waitForExistence(timeout: 10), "Loans tab missing")
        loansTab.tap()
        sleep(1)

        // Demo Bostadslån is 2.9 %; the first year card must show it.
        let rateText = app.staticTexts["2.90 %"]
        XCTAssertTrue(rateText.waitForExistence(timeout: 10),
                      "first year card should show the applied interest rate")
        snap("loan-list-rates")

        let addButton = app.buttons["add-loan-button"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 10), "add-loan button missing")
        addButton.tap()
        sleep(1)

        // Start-month menu picker is labelled "Start month, <month>".
        let monthPicker = app.buttons["Start month, January"]
        XCTAssertTrue(monthPicker.waitForExistence(timeout: 10),
                      "loan editor should offer a start-month picker")
        snap("loan-editor-start-month")
    }
}
