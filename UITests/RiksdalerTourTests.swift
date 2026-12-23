import XCTest

/// Programmatic tour of every main view, driven from the Mac over SSH via
/// `xcodebuild test`. Runs inside the simulator, so it needs no Simulator
/// window / WindowServer access. Screenshots are attached with
/// `.keepAlways` and can be extracted from the `.xcresult` bundle.
///
/// Run:
///   xcodebuild test -project Riksdaler.xcodeproj -scheme Riksdaler \
///     -destination 'platform=iOS Simulator,id=<UDID>' \
///     -only-testing:RiksdalerUITests/RiksdalerTourTests \
///     -resultBundlePath /tmp/ek-tour.xcresult
final class RiksdalerTourTests: XCTestCase {

    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = true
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

    // MARK: - Helpers

    private func snap(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.lifetime = .keepAlways
        attachment.name = name
        add(attachment)
    }

    /// First existing button among the given labels (Swedish first, English fallback).
    private func button(namedAnyOf names: [String]) -> XCUIElement {
        for n in names {
            let b = app.buttons[n]
            if b.exists { return b }
        }
        return app.buttons[names.first ?? ""]
    }

    private func tapButton(namedAnyOf names: [String], timeout: TimeInterval = 5) -> Bool {
        let b = button(namedAnyOf: names)
        guard b.waitForExistence(timeout: timeout) else { return false }
        b.tap()
        return true
    }

    /// Tap an option of the income-type menu in the top bar.
    @discardableResult
    private func tapIncomeType(_ swedish: String, _ english: String) -> Bool {
        let menu = app.buttons["income-type-menu"]
        guard menu.waitForExistence(timeout: 5) else { return false }
        menu.tap()
        sleep(1)
        return tapButton(namedAnyOf: [swedish, english])
    }

    /// Swipe up on the largest on-screen scrollable element (list/table/scrollView).
    private func scrollDown() {
        let candidates: [XCUIElementQuery] = [
            app.collectionViews, app.tables, app.scrollViews
        ]
        for query in candidates {
            let el = query.firstMatch
            if el.exists {
                el.swipeUp()
                return
            }
        }
        // Fallback: swipe on the app window itself.
        app.windows.firstMatch.swipeUp()
    }

    private func tapTab(_ swedish: String, _ english: String) {
        let tab = app.tabBars.buttons[swedish].exists
            ? app.tabBars.buttons[swedish]
            : app.tabBars.buttons[english]
        XCTAssertTrue(tab.waitForExistence(timeout: 5), "tab '\(swedish)' should exist")
        tab.tap()
    }

    /// Dismiss a sheet: tap a cancel/done button if present, else swipe it down.
    private func dismissSheet() {
        if tapButton(namedAnyOf: ["Avbryt", "Cancel", "Klar", "Done", "OK"], timeout: 2) { return }
        app.swipeDown()
    }

    // MARK: - Tour

    func testTourAllViews() throws {
        // 0. Hem (landing tab) — screenshot, then go to Inkomst.
        snap("00-hem")
        tapTab("Inkomst", "Income")
        sleep(1)

        // 1. Inkomst — Nettolön
        snap("01-inkomst-nettolon")
        scrollDown()
        snap("02-inkomst-scrolled")

        // 2. Inkomst — Föräldrapenning (Fkassa calendar)
        XCTAssertTrue(tapIncomeType("Föräldrapenning", "Parental leave"),
                      "Föräldrapenning segment should be tappable")
        sleep(1)
        snap("03-fkassa")
        scrollDown()
        snap("04-fkassa-scrolled")
        scrollDown()
        snap("05-fkassa-scrolled-further")

        // 3. Back to Nettolön
        XCTAssertTrue(tapIncomeType("Nettolön", "Net salary"))
        sleep(1)
        snap("06-nettolon-again")

        // 4. Budget
        tapTab("Budget", "Budget")
        sleep(1)
        snap("07-budget")
        scrollDown()
        snap("08-budget-scrolled")
        // Open the first category row if the sidebar has one.
        let firstCell = app.cells.firstMatch
        if firstCell.waitForExistence(timeout: 3) {
            firstCell.tap()
            sleep(1)
            snap("09-budget-detail")
            if app.navigationBars.buttons.firstMatch.exists {
                app.navigationBars.buttons.firstMatch.tap()
                sleep(1)
            }
        }

        // 5. Budget — add-category sheet (open then cancel, no state change)
        if app.buttons["budget-add-menu"].waitForExistence(timeout: 3) {
            app.buttons["budget-add-menu"].tap()
            sleep(1)
            snap("10-budget-add-menu")
            _ = tapButton(namedAnyOf: ["Ny kategori", "New category"], timeout: 3)
            sleep(1)
            snap("11-budget-category-editor")
            dismissSheet()
        }

        // 6. Lån
        tapTab("Lån", "Loans")
        sleep(1)
        snap("12-lan")
        scrollDown()
        snap("13-lan-scrolled")

        // 7. Lån — add-loan editor (open then cancel)
        if app.buttons["add-loan-button"].waitForExistence(timeout: 3) {
            app.buttons["add-loan-button"].tap()
            sleep(1)
            snap("14-loan-editor")
            dismissSheet()
            sleep(1)
        }
        snap("15-lan-after-editor")

        // 8. Settings is its own tab now
        tapTab("Inställningar", "Settings")
        sleep(1)
        snap("16-settings")
        scrollDown()
        snap("17-settings-scrolled")
        tapTab("Lån", "Loans")
        sleep(1)
        snap("18-back-after-settings")
    }

    /// Smoke test: all five tabs switch.
    /// Opens the seeded Nettolön category and screenshots its Fördelning
    /// donut + legend (rows are read-only linked rows, so amounts must
    /// show grouped, e.g. "39 002 kr").
    func testBudgetCategoryDetail() throws {
        tapTab("Budget", "Budget")
        sleep(1)
        // The category row shows the name as static text inside a cell.
        let row = app.cells.containing(NSPredicate(format: "label CONTAINS %@", "Nettolön")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5), "Nettolön row should exist")
        row.tap()
        sleep(1)
        XCTAssertTrue(app.navigationBars["Nettolön"].waitForExistence(timeout: 5),
                      "category editor should open")
        snap("detail-top")
        scrollDown()
        sleep(1)
        snap("detail-chart")
    }

    // TEMP PROBE: is the add-category sheet's Add button enabled when a
    // default category pre-fills the title (user reported it greyed out)?
    func testProbeDefaultCategoryAddButtonEnabled() throws {
        tapTab("Budget", "Budget")
        sleep(1)
        XCTAssertTrue(app.buttons["budget-add-menu"].waitForExistence(timeout: 5))
        app.buttons["budget-add-menu"].tap()
        sleep(1)
        var picked = false
        for name in ["Övrigt", "Other", "Hälsa", "Health", "Transport",
                     "Nöje & fritid", "Entertainment & leisure", "Livsmedel", "Food", "Boende", "Home"] {
            let b = app.buttons[name]
            if b.waitForExistence(timeout: 2) { b.tap(); picked = true; break }
        }
        XCTAssertTrue(picked, "a default category menu item should exist")
        sleep(2)
        // Scope to the sheet: the + menu behind it also carries the
        // accessibility label "Lägg till".
        let sheet = app.sheets.firstMatch
        let btn = sheet.buttons["Lägg till"].exists ? sheet.buttons["Lägg till"] : sheet.buttons["Add"]
        XCTAssertTrue(btn.waitForExistence(timeout: 5), "Add button should appear in sheet")
        print("PROBE default-category Add isEnabled=\(btn.isEnabled)")
        XCTAssertTrue(btn.isEnabled, "Add should be enabled when a default category pre-fills the title")
    }

    // TEMP PROBE: typing a title into a fresh "Ny kategori" sheet.
    func testProbeTypedTitleEnablesAddButton() throws {
        tapTab("Budget", "Budget")
        sleep(1)
        XCTAssertTrue(app.buttons["budget-add-menu"].waitForExistence(timeout: 5))
        app.buttons["budget-add-menu"].tap()
        sleep(1)
        XCTAssertTrue(tapButton(namedAnyOf: ["Ny kategori", "New category"]), "Ny kategori should exist")
        sleep(2)
        let field = app.textFields["Ny kategori"].exists ? app.textFields["Ny kategori"] : app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5), "title field should appear")
        field.tap()
        field.typeText("Probtitel")
        sleep(2)
        let sheet = app.sheets.firstMatch
        let btn = sheet.buttons["Lägg till"].exists ? sheet.buttons["Lägg till"] : sheet.buttons["Add"]
        XCTAssertTrue(btn.waitForExistence(timeout: 5), "Add button should appear in sheet")
        print("PROBE typed-title Add isEnabled=\(btn.isEnabled)")
        XCTAssertTrue(btn.isEnabled, "Add should be enabled once a title is typed")
    }

    func testTabsSmoke() throws {
        snap("smoke-hem")
        tapTab("Inkomst", "Income")
        snap("smoke-inkomst")
        tapTab("Budget", "Budget")
        snap("smoke-budget")
        tapTab("Lån", "Loans")
        snap("smoke-lan")
        tapTab("Inställningar", "Settings")
        snap("smoke-settings")
    }
}
