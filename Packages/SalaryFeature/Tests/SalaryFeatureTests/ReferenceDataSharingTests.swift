import XCTest
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import EconomyKit
@testable import SalaryFeature

final class ReferenceDataSharingTests: XCTestCase {
    override func tearDown() {
        UserDefaults.standard.removeObject(forKey: ReferenceDataSharing.storageKey)
        super.tearDown()
    }

    func testUndecidedAndDeclinedBlockReferenceDataRequests() async {
        UserDefaults.standard.removeObject(forKey: ReferenceDataSharing.storageKey)
        XCTAssertFalse(ReferenceDataSharing.allowsReferenceDataRequests)

        ReferenceDataSharing.set(.declined)
        XCTAssertFalse(ReferenceDataSharing.allowsReferenceDataRequests)

        let request = URLRequest(url: URL(string: "https://example.com")!)
        do {
            _ = try await PublicAPIClient.fetch(request, as: EmptyResponse.self, context: "consent test")
            XCTFail("Declined consent must prevent the request")
        } catch let error as PublicAPIError {
            XCTAssertEqual(error, .invalidResponse("Reference-data sharing has not been allowed"))
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testTaxTableFetcherAlsoRequiresConsent() async {
        ReferenceDataSharing.set(.declined)
        do {
            _ = try await SkattService.kolumner(tabell: 29, år: 2026)
            XCTFail("Declined consent must prevent the tax-table request")
        } catch SkattError.badResponse(let status) {
            XCTAssertEqual(status, -1)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testAllowedChoicePermitsRequest() {
        ReferenceDataSharing.set(.allowed)
        XCTAssertTrue(ReferenceDataSharing.allowsReferenceDataRequests)
    }
}

private struct EmptyResponse: Decodable {}
