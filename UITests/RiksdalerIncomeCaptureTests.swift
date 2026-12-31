import XCTest
import Foundation

/// Capture helper: launch the Income tab and save a screenshot only after
/// the Tax and Salary sections exist. This uses UI hierarchy readiness,
/// not simulator console output or a fixed sleep.
final class RiksdalerIncomeCaptureTests: XCTestCase {

    private func waitForAnyStaticText(_ app: XCUIApplication,
                                      labels: [String],
                                      timeout: TimeInterval) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            for label in labels where app.staticTexts[label].exists {
                return true
            }
            Thread.sleep(forTimeInterval: 0.2)
        }
        return false
    }

    func testCaptureIncomeWhenReady() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-EkReset", "-EkSkipOnboarding", "-EkSeed", "-EkPro", "-EkTab", "1"]
        app.launch()

        XCTAssertTrue(app.tabBars.element(boundBy: 0).waitForExistence(timeout: 30),
                      "Tab bar missing")
        XCTAssertTrue(waitForAnyStaticText(app, labels: ["Tax", "Skatt"], timeout: 30),
                      "Tax section missing")
        XCTAssertTrue(waitForAnyStaticText(app, labels:
                                           ["Monthly salary", "Full-time salary", "Månadslön", "Heltidslön"],
                                           timeout: 30),
                      "Salary section missing")

        let screenshot = XCUIScreen.main.screenshot()
        let url = URL(fileURLWithPath: "/tmp/rik-income-capture.png")
        try screenshot.pngRepresentation.write(to: url)
    }
}
