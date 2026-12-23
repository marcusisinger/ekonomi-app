import XCTest

/// Temporary probe: reproduce the "Lägg till greyed out despite a title"
/// state. Two entry paths into the add-category sheet:
///  1. Pick a default category (title pre-filled) — button should be enabled.
///  2. "Ny kategori", then type a title — button should enable.
/// Run:
///   xcodebuild test -project Riksdaler.xcodeproj -scheme Riksdaler \
///     -destination 'platform=iOS Simulator,id=<UDID>' \
///     -only-testing:RiksdalerUITests/RiksdalerAddButtonProbeTests
final class RiksdalerAddButtonProbeTests: XCTestCase {

    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-EkSkipOnboarding", "-EkSeed"]
        app.launch()
        XCTAssertTrue(app.tabBars.element(boundBy: 0).waitForExistence(timeout: 15),
                      "tab bar should appear after launch")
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

    private func addButton() -> XCUIElement {
        if app.buttons["Lägg till"].exists { return app.buttons["Lägg till"] }
        return app.buttons["Add"]
    }

    private func openAddMenu() -> Bool {
        guard app.buttons["budget-add-menu"].waitForExistence(timeout: 5) else { return false }
        app.buttons["budget-add-menu"].tap()
        sleep(1)
        return true
    }

    private func tapMenuItem(namedAnyOf names: [String], timeout: TimeInterval = 3) -> Bool {
        for n in names {
            let b = app.buttons[n]
            if b.waitForExistence(timeout: timeout) { b.tap(); return true }
        }
        return false
    }

    func testDefaultCategoryAddButtonEnabled() throws {
        let budget = app.tabBars.buttons["Budget"].exists
            ? app.tabBars.buttons["Budget"] : app.tabBars.buttons["Budget"]
        XCTAssertTrue(budget.waitForExistence(timeout: 5))
        budget.tap()
        sleep(1)

        XCTAssertTrue(openAddMenu(), "add menu should open")
        let picked = tapMenuItem(namedAnyOf: ["Övrigt", "Other", "Hälsa", "Health",
                                              "Transport", "Nöje & fritid", "Entertainment & leisure",
                                              "Livsmedel", "Food", "Boende", "Home"])
        XCTAssertTrue(picked, "a default category menu item should exist")
        sleep(1)
        snap("probe-default-sheet")
        let btn = addButton()
        XCTAssertTrue(btn.waitForExistence(timeout: 5), "Add button should appear in sheet")
        print("PROBE default-category Add isEnabled=\(btn.isEnabled)")
        XCTAssertTrue(btn.isEnabled, "Add should be enabled when a default category pre-fills the title")
    }

    func testTypedTitleEnablesAddButton() throws {
        let budget = app.tabBars.buttons["Budget"]
        XCTAssertTrue(budget.waitForExistence(timeout: 5))
        budget.tap()
        sleep(1)

        XCTAssertTrue(openAddMenu(), "add menu should open")
        XCTAssertTrue(tapMenuItem(namedAnyOf: ["Ny kategori", "New category"]), "Ny kategori should exist")
        sleep(1)
        snap("probe-new-category-empty")
        let field = app.textFields["Ny kategori"].exists
            ? app.textFields["Ny kategori"] : app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5), "title field should appear")
        field.tap()
        field.typeText("Probtitel")
        sleep(1)
        snap("probe-new-category-typed")
        let btn = addButton()
        XCTAssertTrue(btn.waitForExistence(timeout: 5), "Add button should appear in sheet")
        print("PROBE typed-title Add isEnabled=\(btn.isEnabled)")
        XCTAssertTrue(btn.isEnabled, "Add should be enabled once a title is typed")
    }
}
