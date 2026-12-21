import XCTest
@testable import SalaryFeature

/// Dagpenning math per Socialförsäkringsbalken 2010:110, 2 kap.
/// § 18: 80 % of SGI, reduced by factor 0.97; § 19: 90 days at the
/// 180 kr floor; § 20: SGI capped at 10 × prisbasbelopp; § 22: tax.
final class FkassaTests: XCTestCase {

    /// 30 000 kr/month → SGI 360 000, below the 10 × 52 500 cap.
    func testBruttoBelowCap() {
        XCTAssertEqual(
            FkassaAPI.dagpenningBrutto(lön: 30_000, maxSgi: 525_000),
            0.97 * 0.8 / 365 * 360_000,
            accuracy: 0.001
        )
    }

    /// Salary above the cap must not raise the dagpenning.
    func testBruttoCappedAtTenTimesPbb() {
        XCTAssertEqual(
            FkassaAPI.dagpenningBrutto(lön: 200_000, maxSgi: 525_000),
            0.97 * 0.8 / 365 * 525_000,
            accuracy: 0.001
        )
    }

    /// Very low salary hits the 250 kr floor (grundnivå, 2 kap. 19 §).
    func testBruttoFloor() {
        XCTAssertEqual(FkassaAPI.dagpenningBrutto(lön: 1_000, maxSgi: 525_000), 250)
        XCTAssertEqual(FkassaAPI.dagpenningBrutto(lön: 0, maxSgi: 525_000), 250)
    }

    /// Net dagpenning applies the effective tax rate, rounded to whole kronor.
    func testNetDagpenningTax() {
        let brutto = FkassaAPI.dagpenningBrutto(lön: 30_000, maxSgi: 525_000)
        XCTAssertEqual(
            FkassaAPI.dagpenning(lön: 30_000, maxSgi: 525_000, skattesats: 32.5),
            Int(round(brutto * 0.675))
        )
        // 0 % tax returns the rounded gross.
        XCTAssertEqual(
            FkassaAPI.dagpenning(lön: 30_000, maxSgi: 525_000, skattesats: 0),
            Int(round(brutto))
        )
    }
}
