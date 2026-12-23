import XCTest

/// Verifies the paywall loads the local StoreKit product. This only
/// passes when the scheme's StoreKit Configuration is attached (it is
/// applied to `xcodebuild test` launches, just like Xcode Run) and the
/// product in Configuration/Ekonomi.storekit has a price. Without the
/// config, Product.products(for:) returns [] and the buy button stays
/// disabled with an error message.
final class PaywallTests: XCTestCase {

    func testPaywallBuyButtonShowsPrice() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-EkSkipOnboarding", "-EkShowPaywall"]
        app.launch()
        defer { app.terminate() }

        // The buy button label is "Buy once — <price>" / "Köp en gång — <pris>".
        // The em dash only appears once a product has actually loaded.
        let pricedButton = app.buttons.matching(
            NSPredicate(format: "label CONTAINS '—'"))
        XCTAssertTrue(pricedButton.firstMatch.waitForExistence(timeout: 20),
                      "buy button should show a price once the product loads")

        let error = app.staticTexts.containing(
            NSPredicate(format: "label CONTAINS %@", "Could not fetch the product"))
            .firstMatch
        XCTAssertFalse(error.waitForExistence(timeout: 2),
                       "paywall should not show the product-fetch error")
    }
}
