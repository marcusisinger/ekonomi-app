import XCTest

/// Crash probe: drives the Budget interactions that are most likely to hit
/// "Fatal error: Index out of range" (reported on the phone, 2026-12-21):
/// emptying a category's subcategories, the Balans chart, linking a loan
/// into an existing category, a new category with zero subcategories, and
/// double-adding an income snapshot. Each step asserts the app is still in
/// the foreground, so a crash fails the test at the offending step.
final class EkonomiCrashProbeTests: XCTestCase {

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

    private func alive(_ step: String) {
        XCTAssertEqual(app.state, .runningForeground, "app crashed at step: \(step)")
    }

    private func snap(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.lifetime = .keepAlways
        attachment.name = name
        add(attachment)
    }

    private func tapTab(_ name: String) {
        let tab = app.tabBars.buttons[name]
        XCTAssertTrue(tab.waitForExistence(timeout: 10), "tab \(name) missing")
        tab.tap()
        alive("tap tab \(name)")
    }

    /// SwiftUI Menu items surface as buttons (not menuItems) in the
    /// accessibility hierarchy here — try buttons first, menuItems second.
    @discardableResult
    private func tapMenuItem(_ name: String, timeout: TimeInterval = 5) -> Bool {
        for query in [app.buttons[name].firstMatch, app.menuItems[name].firstMatch] {
            if query.waitForExistence(timeout: timeout) {
                query.tap()
                return true
            }
        }
        return false
    }

    /// Scroll the Budget list to the top so the + button is on screen,
    /// open the add menu, and tap the named item. Retries a few times:
    /// menu taps on the simulator are flaky right after navigation.
    @discardableResult
    private func tapAddMenuItem(_ name: String) -> Bool {
        for _ in 0..<3 {
            for _ in 0..<3 {
                (app.tables.firstMatch.exists ? app.tables.firstMatch : app.collectionViews.firstMatch).swipeDown()
                Thread.sleep(forTimeInterval: 0.3)
            }
            let menu = app.buttons["budget-add-menu"]
            guard menu.waitForExistence(timeout: 5) else { continue }
            menu.tap()
            Thread.sleep(forTimeInterval: 0.8)
            if tapMenuItem(name, timeout: 3) { return true }
        }
        return false
    }

    /// Leave a pushed detail view: nav-bar back button when present,
    /// otherwise re-tap the Budget tab (NavigationSplitView on compact
    /// devices shows the primary column again).
    private func goBack() {
        let back = app.navigationBars.buttons.firstMatch
        if back.waitForExistence(timeout: 2) {
            back.tap()
        } else {
            tapTab("Budget")
        }
        Thread.sleep(forTimeInterval: 0.8)
        alive("goBack")
    }

    /// Swipe-delete every swipeable row in the current list until none can
    /// be swiped anymore (or attempts run out).
    private func swipeDeleteAllRows(maxAttempts: Int = 8) {
        for _ in 0..<maxAttempts {
            alive("swipeDeleteAllRows loop")
            // Prefer the last cell (deleting from the end keeps indices stable).
            guard let cell = app.cells.allElementsBoundByIndex.last else { return }
            cell.swipeLeft()
            let delete = app.buttons["Ta bort"].firstMatch
            guard delete.waitForExistence(timeout: 2) else { return }
            delete.tap()
            Thread.sleep(forTimeInterval: 0.4)
        }
    }

    func testBudgetCrashProbe() {
        tapTab("Budget")
        Thread.sleep(forTimeInterval: 1.0)

        // 1. Open the "Hem" category and delete ALL its subcategories.
        let hem = app.cells.containing(NSPredicate(format: "label CONTAINS[c] %@", "Hem")).firstMatch
        XCTAssertTrue(hem.waitForExistence(timeout: 8), "Hem cell missing")
        hem.tap()
        Thread.sleep(forTimeInterval: 1.0)
        alive("open Hem detail")
        snap("probe-01-hem-detail")

        swipeDeleteAllRows()
        alive("delete all subcategories of Hem")
        snap("probe-02-hem-empty")

        // Add one subcategory back, then navigate away via Balans.
        let addSub = app.buttons["Ny utgift"].firstMatch
        if addSub.waitForExistence(timeout: 4) {
            addSub.tap()
            Thread.sleep(forTimeInterval: 0.5)
        }
        alive("add subcategory back")

        // 2. Open Balans (chart over all expense categories).
        goBack()
        let balans = app.cells.containing(NSPredicate(format: "label CONTAINS[c] %@", "Balans")).firstMatch
        if balans.waitForExistence(timeout: 5) {
            balans.tap()
            Thread.sleep(forTimeInterval: 1.0)
            alive("open Balans")
            snap("probe-03-balans")
            goBack()
        }

        // 3. Link first loan as new category, then second loan into "Hem".
        func linkLoan(intoExisting: Bool) {
            guard tapAddMenuItem("Lånebelopp") else {
                XCTFail("Lånebelopp menu item missing")
                return
            }
            Thread.sleep(forTimeInterval: 0.8)
            // Pick the first loan in the choice list.
            guard let loanRow = app.cells.allElementsBoundByIndex.first else { return }
            loanRow.tap()
            Thread.sleep(forTimeInterval: 0.8)
            if intoExisting {
                let hemRow = app.cells.containing(NSPredicate(format: "label CONTAINS[c] %@", "Hem")).firstMatch
                if hemRow.waitForExistence(timeout: 4) { hemRow.tap() }
            } else {
                let newCat = app.buttons["Ny kategori"].firstMatch
                if newCat.waitForExistence(timeout: 4) { newCat.tap() }
            }
            Thread.sleep(forTimeInterval: 0.8)
            alive("linkLoan intoExisting=\(intoExisting)")
        }
        linkLoan(intoExisting: false)
        linkLoan(intoExisting: true)
        snap("probe-04-linked-loans")

        // 4. New category with ZERO subcategories.
        guard tapAddMenuItem("Ny kategori") else {
            XCTFail("Ny kategori menu item missing")
            return
        }
        Thread.sleep(forTimeInterval: 0.8)
        let titleField = app.textFields["Ny kategori"].firstMatch
        if titleField.waitForExistence(timeout: 4) {
            titleField.tap()
            titleField.typeText("Testtom")
        }
        swipeDeleteAllRows(maxAttempts: 4)
        alive("delete only subcategory of new category")
        snap("probe-05-new-cat-empty")
        let save = app.buttons["Lägg till"].firstMatch
        if save.waitForExistence(timeout: 4) { save.tap() }
        Thread.sleep(forTimeInterval: 0.8)
        alive("save new category with zero subcategories")

        // 5. Add the same income snapshot twice (Lön tab).
        tapTab("Inkomst")
        Thread.sleep(forTimeInterval: 1.0)
        let addIncome = app.buttons["Lägg till inkomst i budget"].firstMatch
        if addIncome.waitForExistence(timeout: 6) {
            addIncome.tap()
            Thread.sleep(forTimeInterval: 0.3)
            addIncome.tap() // double-tap
            Thread.sleep(forTimeInterval: 0.8)
            alive("double add income snapshot")
        }
        tapTab("Budget")
        Thread.sleep(forTimeInterval: 1.0)
        alive("final Budget view")
        snap("probe-06-final")
    }
}
