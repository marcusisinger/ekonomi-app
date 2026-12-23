import XCTest

/// Smoke test for the föräldrapenning (Fkassa) view: the navigation title
/// sits inline in the top bar, and calendar drag-painting is behind a
/// toggle that starts off.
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

    func testFkassaTitleInlineAndPaintToggleOffByDefault() throws {
        let incomeTab = app.tabBars.buttons["Inkomst"].exists
            ? app.tabBars.buttons["Inkomst"]
            : app.tabBars.buttons["Income"]
        XCTAssertTrue(incomeTab.waitForExistence(timeout: 10), "Income tab missing")
        incomeTab.tap()
        sleep(1)

        // Switch to föräldrapenning.
        let parental = app.buttons["Föräldrapenning"].exists
            ? app.buttons["Föräldrapenning"]
            : app.buttons["Parental leave"]
        XCTAssertTrue(parental.waitForExistence(timeout: 10), "parental-leave segment missing")
        parental.tap()
        sleep(2)

        // Trial auto-starts on first launch, so the Pro calendar shows.
        let paintToggle = app.buttons["calendar-paint-mode"]
        XCTAssertTrue(paintToggle.waitForExistence(timeout: 10), "paint-mode toggle missing")
        XCTAssertEqual(paintToggle.value as? String ?? "", "0",
                       "paint mode should be off by default")
        snap("fkassa-title-inline-paint-off")

        paintToggle.tap()
        sleep(1)
        snap("fkassa-paint-on")
    }
}
