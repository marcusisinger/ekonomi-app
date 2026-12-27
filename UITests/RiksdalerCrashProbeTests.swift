import XCTest

/// Crash probe: drives the Budget interactions that are most likely to hit
/// "Fatal error: Index out of range" (reported on the phone, 2026-12-21):
/// emptying a category's subcategories, the Balans chart, linking a loan
/// into an existing category, a new category with zero subcategories, and
/// double-adding an income snapshot. Each step asserts the app is still in
/// the foreground, so a crash fails the test at the offending step.
final class RiksdalerCrashProbeTests: XCTestCase {

    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = true
        app = XCUIApplication()
        // -EkPro: loan linking is Pro-gated; without it the probe hits the paywall.
        // -EkReset: wipe persisted data first, or links made by an earlier run
        // disable the same loans in this one.
        app.launchArguments = ["-EkReset", "-EkSkipOnboarding", "-EkSeed", "-EkPro"]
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
        // Simulator locale is English; accept the English tab title too.
        let english: [String: String] = ["Hem": "Home", "Inkomst": "Income", "Lån": "Loans", "Inställningar": "Settings"]
        let tab = app.tabBars.buttons[name].exists ? app.tabBars.buttons[name]
            : app.tabBars.buttons[english[name] ?? name]
        XCTAssertTrue(tab.waitForExistence(timeout: 10), "tab \(name) missing")
        tab.tap()
        alive("tap tab \(name)")
    }

    /// SwiftUI Menu items surface as buttons (not menuItems) in the
    /// accessibility hierarchy here. Poll instead of blocking per query:
    /// a waitForExistence on a type that never appears burns the whole
    /// timeout and the menu can close in between.
    /// `names` tries Swedish first, then English: the simulator locale is
    /// English, so Swedish-only lookups never match menu items.
    @discardableResult
    private func tapMenuItem(_ names: [String], timeout: TimeInterval = 6) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            for name in names {
                let predicate = NSPredicate(format: "label CONTAINS[c] %@", name)
                for query in [app.buttons[name].firstMatch, app.menuItems[name].firstMatch,
                              app.buttons.matching(predicate).firstMatch,
                              app.menuItems.matching(predicate).firstMatch] {
                    if query.exists { query.tap(); return true }
                }
            }
            Thread.sleep(forTimeInterval: 0.2)
        }
        return false
    }

    /// Open the add menu and tap the named item. The + button lives in a
    /// safeAreaInset, so it stays on screen regardless of scroll — only
    /// scroll back to the top if it is missing (e.g. still on a detail
    /// view after navigation). Retries a few times: menu taps on the
    /// simulator are flaky right after navigation.
    @discardableResult
    private func tapAddMenuItem(_ names: [String]) -> Bool {
        let menu = app.buttons["budget-add-menu"]
        for _ in 0..<4 {
            if !menu.exists {
                for _ in 0..<3 {
                    (app.tables.firstMatch.exists ? app.tables.firstMatch : app.collectionViews.firstMatch).swipeDown()
                    Thread.sleep(forTimeInterval: 0.3)
                }
            }
            guard menu.waitForExistence(timeout: 6) else { continue }
            // Existence != hittable: right after navigation the glass
            // toolbar can report the button with a zero-sized frame, and
            // tap() then synthesises at hit point {-1,-1} and is lost.
            for _ in 0..<15 where !menu.isHittable { Thread.sleep(forTimeInterval: 0.2) }
            guard menu.isHittable else { continue }
            menu.tap()
            // Toolbar menus (iOS 26 glass) animate in slowly on first open.
            Thread.sleep(forTimeInterval: 1.2)
            if tapMenuItem(names, timeout: 6) { return true }
            // A menu that opened but wasn't recognised must be closed
            // before the next tap, or the tap toggles it shut.
            dismissOpenMenu()
        }
        return false
    }

    /// Close a possibly-open menu by tapping empty space in the middle
    /// of the screen. No-op if no menu is open.
    private func dismissOpenMenu() {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        Thread.sleep(forTimeInterval: 0.5)
    }

    /// Wait until a presented sheet has dismissed (the Budget + menu is
    /// back). A sheet can linger for several seconds on the glass
    /// toolbar; starting the next step while it is up makes the menu
    /// look missing for the whole retry budget. Drag the sheet down
    /// once if it is still up after a wait.
    private func waitForSheetDismissed() {
        let menu = app.buttons["budget-add-menu"]
        if menu.waitForExistence(timeout: 8) { return }
        let list = app.tables.firstMatch.exists ? app.tables.firstMatch : app.collectionViews.firstMatch
        if list.exists { list.swipeDown(); Thread.sleep(forTimeInterval: 0.5) }
        _ = menu.waitForExistence(timeout: 8)
    }

    /// Truncated accessibility hierarchy, for failure diagnostics only.
    private func hierarchySnippet() -> String {
        String(app.debugDescription.prefix(6000))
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
        // Wait for the Budget list (its + menu) instead of a fixed sleep.
        // If the back tap hit the wrong button (or the detail is sticky),
        // fall back to re-tapping the Budget tab so the list is showing.
        if !app.buttons["budget-add-menu"].waitForExistence(timeout: 5) {
            tapTab("Budget")
            _ = app.buttons["budget-add-menu"].waitForExistence(timeout: 5)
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

    /// Minimal probe: does the Budget + menu open at all, right after launch?
    func testBudgetAddMenuOpens() throws {
        tapTab("Budget")
        Thread.sleep(forTimeInterval: 1.0)
        let menu = app.buttons["budget-add-menu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 10), "budget-add-menu button missing")
        for _ in 0..<15 where !menu.isHittable { Thread.sleep(forTimeInterval: 0.2) }
        menu.tap()
        Thread.sleep(forTimeInterval: 1.2)
        // Menu items surface as buttons, not menuItems, in this app;
        // simulator locale is English, so accept either language.
        let item = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Ny kategori' OR label CONTAINS[c] 'New category'")).firstMatch
        XCTAssertTrue(item.waitForExistence(timeout: 6), "Ny kategori menu item missing; hierarchy:\n\(hierarchySnippet())")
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
            guard tapAddMenuItem(["Lånebelopp", "Loan payment"]) else {
                XCTFail("Lånebelopp menu item missing; hierarchy:\n\(hierarchySnippet())")
                snap("probe-04-menu-missing")
                return
            }
            Thread.sleep(forTimeInterval: 0.8)
            // Loan rows are buttons, labelled e.g. "Billån, 3 800 kr/mån"
            // (not cells). Already-linked loans are disabled, so try each
            // row in turn and verify success by the placement list
            // appearing. Re-query a fresh element per candidate and wait
            // for hittability: elements bound once from
            // allElementsBoundByIndex go stale while the sheet animates
            // in, and taps on stale frames are silently no-ops (all rows
            // also report isEnabled=false, so don't trust that either).
            let loanQuery = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "kr/mån"))
            let placementMarker = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Ny kategori' OR label CONTAINS[c] 'New category'")).firstMatch
            _ = loanQuery.firstMatch.waitForExistence(timeout: 5)
            var loanPicked = false
            for index in 0..<loanQuery.count {
                let candidate = loanQuery.element(boundBy: index)
                guard candidate.waitForExistence(timeout: 4) else { continue }
                for _ in 0..<15 where !candidate.isHittable { Thread.sleep(forTimeInterval: 0.2) }
                candidate.tap()
                Thread.sleep(forTimeInterval: 0.5)
                if placementMarker.waitForExistence(timeout: 3) { loanPicked = true; break }
            }
            guard loanPicked else {
                XCTFail("No loan choice advanced to the placement list; hierarchy:\n\(hierarchySnippet())")
                snap("probe-04-loan-choice-missing")
                return
            }
            // The sheet switches from the loan choice to the placement
            // list; "Ny kategori" / "New category" marks that state.
            Thread.sleep(forTimeInterval: 0.5)
            // Placement list rows are Buttons, not cells (rowContaining only
            // searches cells and would silently tap the wrong thing).
            if intoExisting {
                let hemRow = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Hem")).firstMatch
                var hemFound = hemRow.waitForExistence(timeout: 8)
                if !hemFound {
                    // The placement List may need scrolling to reveal Hem.
                    let list = app.tables.firstMatch.exists ? app.tables.firstMatch : app.collectionViews.firstMatch
                    if list.exists { list.swipeUp(); Thread.sleep(forTimeInterval: 0.5) }
                    hemFound = hemRow.waitForExistence(timeout: 5)
                }
                guard hemFound else {
                    XCTFail("Hem placement button missing; hierarchy:\n\(hierarchySnippet())")
                    snap("probe-04-hem-missing")
                    return
                }
                hemRow.tap()
            } else {
                let newCat = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Ny kategori' OR label CONTAINS[c] 'New category'")).firstMatch
                guard newCat.waitForExistence(timeout: 5) else {
                    XCTFail("Ny kategori placement button missing; hierarchy:\n\(hierarchySnippet())")
                    snap("probe-04-newcat-missing")
                    return
                }
                newCat.tap()
            }
            // The picker is a sheet; wait for it to dismiss before continuing.
            waitForSheetDismissed()
            alive("linkLoan intoExisting=\(intoExisting)")
        }
        linkLoan(intoExisting: false)
        linkLoan(intoExisting: true)
        snap("probe-04-linked-loans")

        // 4. New category with ZERO subcategories.
        guard tapAddMenuItem(["Ny kategori", "New category"]) else {
            XCTFail("Ny kategori menu item missing; hierarchy:\n\(hierarchySnippet())")
            snap("probe-05-menu-missing")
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
        waitForSheetDismissed()
        alive("save new category with zero subcategories")

        // 5. Add the same income snapshot twice (Lön tab).
        tapTab("Inkomst")
        Thread.sleep(forTimeInterval: 1.0)
        let addIncome = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Lägg till inkomst i budget' OR label CONTAINS[c] 'Add income to budget'")).firstMatch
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
