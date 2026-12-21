import XCTest

final class MenuDebugTests: XCTestCase {
    func testDumpAfterBalans() {
        let app = XCUIApplication()
        app.launchArguments = ["-EkSkipOnboarding", "-EkSeed"]
        app.launch()
        XCTAssertTrue(app.tabBars.element(boundBy: 0).waitForExistence(timeout: 15))
        app.tabBars.buttons["Budget"].tap()
        Thread.sleep(forTimeInterval: 1.0)

        let hem = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] %@", "Hem")).firstMatch
        XCTAssertTrue(hem.waitForExistence(timeout: 8), "Hem missing")
        hem.tap()
        Thread.sleep(forTimeInterval: 1.0)
        print("DEBUG after Hem: menu=\(app.buttons["budget-add-menu"].exists) navButtons=\(app.navigationBars.buttons.allElementsBoundByIndex.map { "\($0.label) id=\($0.identifier)" })")

        let back = app.navigationBars.buttons.firstMatch
        if back.waitForExistence(timeout: 2) { back.tap() }
        Thread.sleep(forTimeInterval: 0.8)
        print("DEBUG after back from Hem: menu=\(app.buttons["budget-add-menu"].exists)")

        let balans = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] %@", "Balans")).firstMatch
        XCTAssertTrue(balans.waitForExistence(timeout: 5), "Balans missing")
        balans.tap()
        Thread.sleep(forTimeInterval: 1.0)
        print("DEBUG after Balans: menu=\(app.buttons["budget-add-menu"].exists) navButtons=\(app.navigationBars.buttons.allElementsBoundByIndex.map { "\($0.label) id=\($0.identifier)" }) staticTexts=\(app.staticTexts.allElementsBoundByIndex.filter { !$0.label.isEmpty }.prefix(6).map(\.label))")

        let back2 = app.navigationBars.buttons.firstMatch
        if back2.waitForExistence(timeout: 2) { back2.tap() }
        Thread.sleep(forTimeInterval: 0.8)
        print("DEBUG after back from Balans: menu=\(app.buttons["budget-add-menu"].exists)")
        print("DEBUG buttons now: \(app.buttons.allElementsBoundByIndex.prefix(12).map { "\($0.label) id=\($0.identifier)" })")

        let menu = app.buttons["budget-add-menu"]
        if menu.exists {
            menu.tap()
            Thread.sleep(forTimeInterval: 1.0)
            print("DEBUG after menu tap: buttons=\(app.buttons.allElementsBoundByIndex.filter { $0.label.contains("kategori") || $0.label.contains("Lån") }.map { "\($0.label) enabled=\($0.isEnabled)" })")
        }
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.lifetime = .keepAlways
        attachment.name = "debug-after-balans"
        add(attachment)
    }
}
