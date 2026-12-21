import XCTest

final class MenuDebugTests: XCTestCase {
    func testDumpAddMenu() {
        let app = XCUIApplication()
        app.launchArguments = ["-EkSkipOnboarding", "-EkSeed"]
        app.launch()
        XCTAssertTrue(app.tabBars.element(boundBy: 0).waitForExistence(timeout: 15))
        let budget = app.tabBars.buttons["Budget"]
        XCTAssertTrue(budget.waitForExistence(timeout: 10))
        budget.tap()
        Thread.sleep(forTimeInterval: 1.5)
        let menu = app.buttons["budget-add-menu"]
        print("DEBUG menu exists: \(menu.exists)")
        print("DEBUG tables: \(app.tables.count), collectionViews: \(app.collectionViews.count)")
        print("DEBUG cells: \(app.cells.allElementsBoundByIndex.map(\.label))")
        print("DEBUG staticTexts: \(app.staticTexts.allElementsBoundByIndex.filter { !$0.label.isEmpty }.prefix(12).map(\.label))")
        guard menu.exists else { return }
        menu.tap()
        Thread.sleep(forTimeInterval: 1.0)
        print("DEBUG menuItems: \(app.menuItems.allElementsBoundByIndex.map { "\($0.label) enabled=\($0.isEnabled)" })")
        print("DEBUG buttons: \(app.buttons.allElementsBoundByIndex.filter { $0.label.contains("kategori") || $0.label.contains("Lån") || $0.label.contains("penning") || $0.label.contains("Import") }.map { "\($0.label) enabled=\($0.isEnabled)" })")
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.lifetime = .keepAlways
        attachment.name = "debug-menu-open"
        add(attachment)
    }
}
