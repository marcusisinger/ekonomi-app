import XCTest

/// Crash probe for the Home overview polish: a surplus tip opens the first
/// loan with its exact extra-amortization suggestion ready to apply.
final class RiksdalerHomePolishTests: XCTestCase {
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

    func testTipPreparesLoanSuggestionAndApplyButtonWorks() {
        let tipButton = app.buttons["surplus-tip-loans"]
        XCTAssertTrue(tipButton.waitForExistence(timeout: 15), "seeded surplus tip missing")
        tipButton.tap()

        let applyButton = app.buttons["loan-apply-tip"]
        XCTAssertTrue(applyButton.waitForExistence(timeout: 15),
                      "tip did not open the prepared loan suggestion")
        let extraField = app.textFields["loan-extra-amortization"]
        XCTAssertTrue(extraField.waitForExistence(timeout: 10),
                      "extra-amortization field missing")

        applyButton.tap()
        XCTAssertFalse(app.buttons["loan-apply-tip"].waitForExistence(timeout: 5),
                       "suggestion card should clear after Apply")
        XCTAssertTrue(app.textFields["loan-extra-amortization"].waitForExistence(timeout: 10),
                      "loan editor did not survive applying the suggestion")
    }
}
