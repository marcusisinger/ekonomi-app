import XCTest

final class RiksdalerFkassaDebugTests: XCTestCase {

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

    func testDumpTreeAfterClearTap() throws {
        let incomeTab = app.tabBars.buttons["Inkomst"].exists
            ? app.tabBars.buttons["Inkomst"]
            : app.tabBars.buttons["Income"]
        incomeTab.tap()
        sleep(1)
        let parental = app.buttons["Föräldrapenning"].exists
            ? app.buttons["Föräldrapenning"]
            : app.buttons["Parental leave"]
        parental.tap()
        sleep(2)

        let clear = app.buttons["calendar-clear-month"]
        XCTAssertTrue(clear.waitForExistence(timeout: 10), "calendar clear button missing")
        clear.tap()
        sleep(2)

        // Print every element whose label or identifier mentions Rensa/Clear/confirm/Avbryt/Cancel.
        var found: [String] = []
        for el in app.descendants(matching: .any) {
            let label = el.label
            let ident = el.identifier
            if ["Rensa", "Clear", "Avbryt", "Cancel", "calendar-clear-confirm"].contains(where: { label.contains($0) || ident.contains($0) }) {
                found.append("\(el.elementType.rawValue) label=\(label.debugDescription) ident=\(ident.debugDescription) enabled=\(el.isEnabled)")
            }
        }
        XCTFail("DEBUG-DUMP alerts=\(app.alerts.count) sheets=\(app.sheets.count) windows=\(app.windows.count)\n" + found.joined(separator: "\n"))
    }
}
