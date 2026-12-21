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
    /// accessibility hierarchy here. Poll instead of blocking per query:
    /// a waitForExistence on a type that never appears burns the whole
    /// timeout and the menu can close in between.
    @discardableResult
    private func tapMenuItem(_ name: String, timeout: TimeInterval = 5) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            let candidates: [(String, XCUIElement)] = [
                ("exact-button", app.buttons[name].firstMatch),
                ("menuItem", app.menuItems[name].firstMatch),
                ("contains-button", app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", name)).firstMatch),
            ]
            for (kind, query) in candidates {
                if query.exists {
                    print("DEBUG tapMenuItem(\(name)) matched via \(kind), frame=\(query.frame)")
                    query.tap()
                    return true
                }
            }
            Thread.sleep(forTimeInterval: 0.2)
        }
        print("DEBUG tapMenuItem(\(name)) timed out")
        return false
    }

    /// Open the add menu and tap the named item. The + button lives in a
    /// safeAreaInset, so it stays on screen regardless of scroll — only
    /// scroll back to the top if it is missing (e.g. still on a detail
    /// view after navigation). Retries a few times: menu taps on the
    /// simulator are flaky right after navigation.
    @discardableResult
    private func tapAddMenuItem(_ name: String) -> Bool {
        let menu = app.buttons["budget-add-menu"]
        for attempt in 0..<3 {
            if !menu.exists {
                for _ in 0..<3 {
                    (app.tables.firstMatch.exists ? app.tables.firstMatch : app.collectionViews.firstMatch).swipeDown()
                    Thread.sleep(forTimeInterval: 0.3)
                }
            }
            guard menu.waitForExistence(timeout: 5) else { print("DEBUG attempt \(attempt): menu missing"); continue }
            print("DEBUG attempt \(attempt): tapping menu frame=\(menu.frame)")
            menu.tap()
            Thread.sleep(forTimeInterval: 0.5)
            if tapMenuItem(name, timeout: 3) { return true }
        }
        func describe(_ e: XCUIElement) -> String { "label=\(e.label) id=\(e.identifier)" }
        let navDesc = app.navigationBars.buttons.allElementsBoundByIndex.map(describe)
        let btnDesc = app.buttons.allElementsBoundByIndex.prefix(12).map(describe)
        let txtDesc = app.staticTexts.allElementsBoundByIndex.filter { !$0.label.isEmpty }.prefix(8).map(\.label)
        print("DEBUG tapAddMenuItem FAILED name=\(name) menu=\(menu.exists) navButtons=\(navDesc) buttons=\(btnDesc) staticTexts=\(txtDesc)")
        return false
    }

    /// The cell whose row contains a staticText with the given label.
    /// Tapping a staticText child does not select the row in this app;
    /// the cell itself must be tapped.
    private func rowContaining(_ label: String) -> XCUIElement {
        for cell in app.cells.allElementsBoundByIndex {
            if cell.descendants(matching: .staticText).matching(NSPredicate(format: "label CONTAINS[c] %@", label)).firstMatch.exists {
                return cell
            }
        }
        return app.cells.firstMatch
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
        // If the back tap hit the wrong button (or the detail is sticky),
        // fall back to re-tapping the Budget tab so the list is showing.
        if !app.buttons["budget-add-menu"].exists {
            tapTab("Budget")
            Thread.sleep(forTimeInterval: 0.5)
        }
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
        let hem = rowContaining("Hem")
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
        let balans = rowContaining("Balans")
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
            // Pick the first ENABLED loan in the choice list (loan rows are
            // buttons, labelled e.g. "Billån, 3 800 kr/mån", not cells).
            // Already-linked loans are disabled, so skip those.
            let loanCandidates = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "kr/mån")).allElementsBoundByIndex
            guard let loanRow = loanCandidates.first(where: { $0.isEnabled && $0.waitForExistence(timeout: 4) }) else {
                print("DEBUG linkLoan(\(intoExisting)): no enabled loan row"); return
            }
            print("DEBUG linkLoan(\(intoExisting)) loanRow label=\(loanRow.label)")
            loanRow.tap()
            Thread.sleep(forTimeInterval: 0.8)
            print("DEBUG linkLoan(\(intoExisting)) after loan tap staticTexts=\(app.staticTexts.allElementsBoundByIndex.filter { !$0.label.isEmpty }.prefix(6).map(\.label)) buttons=\(app.buttons.allElementsBoundByIndex.prefix(10).map(\.label))")
            if intoExisting {
                let hemRow = rowContaining("Hem")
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
