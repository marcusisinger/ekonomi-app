import XCTest
@testable import EconomyKit

final class PensionEstimateTests: XCTestCase {
    // IBB 2026 = 83 400 kr; public-pension cap = 7.5 × IBB / 12
    // = 52 125 kr/month.
    private let ibb = 83_400.0
    private let capMonthly = 52_125.0

    private func input(
        salary: Double,
        preset: CompanyPensionPreset = .none,
        privatePension: Double = 0,
        ibb: Double? = nil
    ) -> PensionEstimateInput {
        PensionEstimateInput(
            grossMonthlySalary: salary,
            inkomstbasbelopp: ibb ?? self.ibb,
            companyPension: preset,
            privatePensionMonthly: privatePension
        )
    }

    func testInkomstbasbelopp2026Constant() {
        XCTAssertEqual(PensionEstimateInput.inkomstbasbelopp2026, 83_400)
    }

    func testInkomstbasbeloppLookup() {
        XCTAssertEqual(PensionEstimateInput.inkomstbasbelopp(forYear: 2026), 83_400)
        XCTAssertEqual(PensionEstimateInput.inkomstbasbelopp(forYear: 2025), 80_600)
        XCTAssertEqual(PensionEstimateInput.inkomstbasbelopp(forYear: 2024), 76_200)
    }

    func testInkomstbasbeloppUnknownYearFallsBackToLatest() {
        XCTAssertEqual(PensionEstimateInput.inkomstbasbelopp(forYear: 2027), 83_400)
        XCTAssertEqual(PensionEstimateInput.inkomstbasbelopp(forYear: 2019), 83_400)
    }

    // MARK: - Public pension

    func testPublicPensionBelowCap() {
        let estimate = estimatePension(input(salary: 40_000))
        XCTAssertEqual(estimate.pensionableMonthly, 40_000, accuracy: 0.001)
        XCTAssertEqual(estimate.inkomstpensionMonthly, 6_400, accuracy: 0.001) // 16%
        XCTAssertEqual(estimate.premiepensionMonthly, 1_000, accuracy: 0.001) // 2.5%
        XCTAssertEqual(estimate.publicPensionMonthly, 7_400, accuracy: 0.001)
    }

    func testPublicPensionAboveCap() {
        let estimate = estimatePension(input(salary: 60_000))
        XCTAssertEqual(estimate.pensionableMonthly, capMonthly, accuracy: 0.001)
        XCTAssertEqual(estimate.inkomstpensionMonthly, 8_340, accuracy: 0.001)
        XCTAssertEqual(estimate.premiepensionMonthly, 1_303.125, accuracy: 0.001)
    }

    func testPublicPensionExactlyAtCap() {
        let estimate = estimatePension(input(salary: capMonthly))
        XCTAssertEqual(estimate.pensionableMonthly, capMonthly, accuracy: 0.001)
        XCTAssertEqual(estimate.publicPensionMonthly, 9_643.125, accuracy: 0.001)
    }

    // MARK: - Company pension presets

    func testITP1OrSafLoBelowCeiling() {
        let estimate = estimatePension(input(salary: 40_000, preset: .itp1OrSafLo))
        XCTAssertEqual(estimate.companyPensionMonthly, 1_800, accuracy: 0.001) // 4.5%
    }

    func testITP1OrSafLoAboveCeiling() {
        let estimate = estimatePension(input(salary: 60_000, preset: .itp1OrSafLo))
        // 4.5% of 52 125 + 30% of (60 000 − 52 125)
        XCTAssertEqual(estimate.companyPensionMonthly, 4_708.125, accuracy: 0.001)
    }

    func testITP2EstimatesITPKOnly() {
        let estimate = estimatePension(input(salary: 40_000, preset: .itp2))
        XCTAssertEqual(estimate.companyPensionMonthly, 800, accuracy: 0.001) // 2%
    }

    func testKapKLBelowCeiling() {
        let estimate = estimatePension(input(salary: 40_000, preset: .kapKL))
        XCTAssertEqual(estimate.companyPensionMonthly, 1_800, accuracy: 0.001) // 4.5%
    }

    func testKapKLAboveCeiling() {
        // Ceiling = 30 × 83 400 / 12 = 208 500 kr/month.
        let estimate = estimatePension(input(salary: 220_000, preset: .kapKL))
        XCTAssertEqual(estimate.companyPensionMonthly, 9_382.5, accuracy: 0.001)
    }

    func testCustomRate() {
        let estimate = estimatePension(input(salary: 40_000, preset: .custom(rate: 0.05)))
        XCTAssertEqual(estimate.companyPensionMonthly, 2_000, accuracy: 0.001)
    }

    func testCustomRateClamped() {
        let high = estimatePension(input(salary: 40_000, preset: .custom(rate: 1.5)))
        XCTAssertEqual(high.companyPensionMonthly, 40_000, accuracy: 0.001)
        let low = estimatePension(input(salary: 40_000, preset: .custom(rate: -0.1)))
        XCTAssertEqual(low.companyPensionMonthly, 0, accuracy: 0.001)
    }

    func testNonePreset() {
        let estimate = estimatePension(input(salary: 40_000, preset: .none))
        XCTAssertEqual(estimate.companyPensionMonthly, 0, accuracy: 0.001)
    }

    // MARK: - Private pension and totals

    func testPrivatePensionPassthroughAndTotal() {
        let estimate = estimatePension(input(salary: 40_000, privatePension: 1_500))
        XCTAssertEqual(estimate.privatePensionMonthly, 1_500, accuracy: 0.001)
        XCTAssertEqual(estimate.totalMonthly, 8_900, accuracy: 0.001) // 7 400 + 1 500
    }

    // MARK: - Defensive clamping

    func testNegativeSalaryClampedToZero() {
        let estimate = estimatePension(input(salary: -5_000, preset: .itp1OrSafLo, privatePension: -100))
        XCTAssertEqual(estimate.pensionableMonthly, 0, accuracy: 0.001)
        XCTAssertEqual(estimate.inkomstpensionMonthly, 0, accuracy: 0.001)
        XCTAssertEqual(estimate.premiepensionMonthly, 0, accuracy: 0.001)
        XCTAssertEqual(estimate.companyPensionMonthly, 0, accuracy: 0.001)
        XCTAssertEqual(estimate.privatePensionMonthly, 0, accuracy: 0.001)
        XCTAssertEqual(estimate.totalMonthly, 0, accuracy: 0.001)
    }

    func testZeroInkomstbasbeloppCapsPublicPensionToZero() {
        let estimate = estimatePension(input(salary: 40_000, ibb: 0))
        XCTAssertEqual(estimate.pensionableMonthly, 0, accuracy: 0.001)
        XCTAssertEqual(estimate.publicPensionMonthly, 0, accuracy: 0.001)
    }
}
