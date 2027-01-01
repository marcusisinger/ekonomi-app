import XCTest

final class RiksdalerSettingsDetailTests: XCTestCase {
    func testHomeDisplayTogglesPersist() {
        let app = launchSettings()
        let round = app.switches["settings.roundHomeAmounts"]
        XCTAssertTrue(round.waitForExistence(timeout: 15))
        XCTAssertTrue(round.isHittable)
        XCTAssertEqual(round.value as? String, "1")
        round.coordinate(withNormalizedOffset: .init(dx: 0.9, dy: 0.5)).tap()
        let updatedRound = app.switches["settings.roundHomeAmounts"]
        XCTAssertTrue(updatedRound.waitForExistence(timeout: 5))
        XCTAssertEqual(updatedRound.value as? String, "0")

        let abbreviate = app.switches["settings.abbreviateHomeAmounts"]
        XCTAssertTrue(abbreviate.waitForExistence(timeout: 5))
        XCTAssertTrue(abbreviate.isHittable)
        XCTAssertEqual(abbreviate.value as? String, "0")
        abbreviate.coordinate(withNormalizedOffset: .init(dx: 0.9, dy: 0.5)).tap()
        let updatedAbbreviate = app.switches["settings.abbreviateHomeAmounts"]
        XCTAssertTrue(updatedAbbreviate.waitForExistence(timeout: 5))
        XCTAssertEqual(updatedAbbreviate.value as? String, "1")

        app.terminate()
        let restored = launchSettings(reset: false)
        let restoredRound = restored.switches["settings.roundHomeAmounts"]
        let restoredAbbreviate = restored.switches["settings.abbreviateHomeAmounts"]
        XCTAssertTrue(restoredRound.waitForExistence(timeout: 15))
        XCTAssertTrue(restoredAbbreviate.waitForExistence(timeout: 5))
        XCTAssertEqual(restoredRound.value as? String, "0")
        XCTAssertEqual(restoredAbbreviate.value as? String, "1")
        restored.terminate()
    }

    func testHouseholdDetailOpens() {
        let app = launchSettings()
        tapSettingsRow("settings.householdRow", in: app)

        let deleteButton = app.buttons["household.deleteButton"]
        XCTAssertTrue(deleteButton.waitForExistence(timeout: 15))
    }

    func testTaxDetailOpens() {
        let app = launchSettings()
        tapSettingsRow("settings.taxRow", in: app)

        let clearCache = app.buttons["settings.clearTaxCache"]
        XCTAssertTrue(clearCache.waitForExistence(timeout: 15))
        XCTAssertTrue(clearCache.label.contains("Rensa cache") || clearCache.label.contains("Clear cache"),
                      "Cache button should use the shortened label")
        let cacheCount = app.staticTexts["settings.clearTaxCacheCount"]
        XCTAssertTrue(cacheCount.waitForExistence(timeout: 5),
                      "The number of removable cached tax tables should be visible")
    }

    func testClearTaxCacheExplainsConsentRequirement() {
        let app = launchSettings()
        tapSettingsRow("settings.taxRow", in: app)

        var clearCache = app.buttons["settings.clearTaxCache"]
        for _ in 0..<20 where !clearCache.isHittable {
            app.swipeUp()
            clearCache = app.buttons["settings.clearTaxCache"]
            _ = clearCache.waitForExistence(timeout: 0.2)
        }
        XCTAssertTrue(clearCache.waitForExistence(timeout: 15))
        XCTAssertTrue(clearCache.isHittable)
        let freshClearCache = app.buttons["settings.clearTaxCache"]
        freshClearCache.tap()

        let ok = app.buttons["OK"]
        XCTAssertTrue(ok.waitForExistence(timeout: 5))
        ok.tap()
        app.terminate()
    }

    func testClearTaxCacheShowsConfirmationWhenSharingAllowed() {
        let app = launchSettings()
        var sharing = app.switches["settings.referenceDataSharing"]
        for _ in 0..<20 where !sharing.isHittable {
            app.swipeUp()
            sharing = app.switches["settings.referenceDataSharing"]
            _ = sharing.waitForExistence(timeout: 0.2)
        }
        XCTAssertTrue(sharing.waitForExistence(timeout: 15))
        XCTAssertTrue(sharing.isHittable)
        var freshSharing = app.switches["settings.referenceDataSharing"]
        if freshSharing.value as? String == "0" {
            freshSharing = app.switches["settings.referenceDataSharing"]
            freshSharing.tap()
        }
        let updatedSharing = app.switches["settings.referenceDataSharing"]
        XCTAssertTrue(updatedSharing.waitForExistence(timeout: 5))
        XCTAssertEqual(updatedSharing.value as? String, "1")

        var taxRow = app.buttons["settings.taxRow"]
        for _ in 0..<20 where !taxRow.isHittable {
            app.swipeDown()
            taxRow = app.buttons["settings.taxRow"]
            _ = taxRow.waitForExistence(timeout: 0.2)
        }
        XCTAssertTrue(taxRow.waitForExistence(timeout: 15))
        XCTAssertTrue(taxRow.isHittable)
        taxRow.tap()

        var clearCache = app.buttons["settings.clearTaxCache"]
        for _ in 0..<20 where !clearCache.isHittable {
            app.swipeUp()
            clearCache = app.buttons["settings.clearTaxCache"]
            _ = clearCache.waitForExistence(timeout: 0.2)
        }
        XCTAssertTrue(clearCache.waitForExistence(timeout: 15))
        XCTAssertTrue(clearCache.isHittable)
        clearCache.tap()

        let alert = app.alerts.element(boundBy: 0)
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        XCTAssertTrue(alert.label.contains("Rensa cache") || alert.label.contains("Clear cache"))
        let ok = app.buttons["OK"]
        XCTAssertTrue(ok.waitForExistence(timeout: 5))
        ok.tap()
        app.terminate()
    }

    func testApiDetailOpens() {
        let app = launchSettings()
        tapSettingsRow("settings.taxRow", in: app)
        tapSettingsRow("settings.apiRow", in: app)
        tapSettingsRow("api-row-skatteverket", in: app)

        let testButton = app.buttons["api.testButton"]
        XCTAssertTrue(testButton.waitForExistence(timeout: 15))
        XCTAssertFalse(testButton.isEnabled, "API testing requires reference-data consent")

        let status = app.staticTexts["api.status"]
        XCTAssertTrue(status.waitForExistence(timeout: 5))
        XCTAssertTrue(status.label.contains("Okänd") || status.label.contains("Unknown"),
                      "Consent-off status must not reuse a cached reachable result")

        let explanation = app.staticTexts["api.testExplanation"]
        XCTAssertTrue(explanation.waitForExistence(timeout: 5))
        XCTAssertTrue(explanation.label.contains("delning") || explanation.label.contains("sharing"),
                      "Disabled API button should explain the consent requirement")
    }

    func testSettingsSectionTitlesArePresent() {
        let app = launchSettings()
        for identifier in ["settings.generalSectionHeader", "settings.displaySectionHeader"] {
            var header = app.staticTexts[identifier]
            for _ in 0..<20 where !header.exists {
                app.swipeUp()
                header = app.staticTexts[identifier]
                _ = header.waitForExistence(timeout: 0.2)
            }
            XCTAssertTrue(header.waitForExistence(timeout: 15),
                          "Missing Settings section header: \(identifier)")
        }
        app.terminate()
    }

    func testPrivacyAndSupportLinksArePresent() {
        let app = launchSettings()
        for identifier in ["settings.privacyPolicy", "settings.support", "settings.eula"] {
            var row = app.buttons[identifier]
            for _ in 0..<20 where !row.isHittable {
                app.swipeUp()
                row = app.buttons[identifier]
                _ = row.waitForExistence(timeout: 0.2)
            }
            XCTAssertTrue(row.waitForExistence(timeout: 15), "Missing link: \(identifier)")
            XCTAssertTrue(row.isHittable, "Link is not hittable: \(identifier)")
        }
        let sharing = app.switches["settings.referenceDataSharing"]
        XCTAssertTrue(sharing.waitForExistence(timeout: 15))
        app.terminate()
    }

    private func launchSettings(reset: Bool = true) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-EkSkipOnboarding", "-EkSeed", "-EkPro", "-EkTab", "4",
        ]
        if reset {
            app.launchArguments.insert("-EkReset", at: 0)
        }
        app.launch()
        return app
    }

    private func tapSettingsRow(_ identifier: String, in app: XCUIApplication) {
        var row = app.buttons[identifier]
        for _ in 0..<20 {
            if row.isHittable { break }
            app.swipeUp()
            row = app.buttons[identifier]
            _ = row.waitForExistence(timeout: 0.2)
        }
        XCTAssertTrue(row.waitForExistence(timeout: 15))
        XCTAssertTrue(row.isHittable)
        row.tap()
    }
}
