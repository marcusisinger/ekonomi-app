import XCTest

/// TEMPORARY debug test — dumps the nav-bar accessibility tree for both
/// income segments. Delete after use.
final class RiksdalerTitleDebugTests: XCTestCase {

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

    private func dumpNavBar(_ label: String) {
        let bars = app.navigationBars.allElementsBoundByIndex
        var lines = ["\(label): \(bars.count) navigationBar(s)"]
        for bar in bars {
            lines.append("  bar frame=\(bar.frame)")
            for el in bar.allElementsBoundByIndex {
                lines.append("    \(el.elementType.rawValue) label=\(el.label.debugDescription) value=\(el.value.debugDescription) frame=\(el.frame)")
            }
        }
        XCTFail(lines.joined(separator: "\n"))
    }

    func testDumpSalaryNavBar() throws {
        let incomeTab = app.tabBars.buttons["Inkomst"].exists
            ? app.tabBars.buttons["Inkomst"]
            : app.tabBars.buttons["Income"]
        XCTAssertTrue(incomeTab.waitForExistence(timeout: 10))
        incomeTab.tap()
        sleep(2)
        dumpNavBar("SALARY")
    }

    func testDumpParentalNavBar() throws {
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
        dumpNavBar("PARENTAL")
    }
}
