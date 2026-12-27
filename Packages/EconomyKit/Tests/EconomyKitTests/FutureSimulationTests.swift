import XCTest
@testable import EconomyKit

final class FutureSimulationTests: XCTestCase {
    private func loanYear(_ payment: Double, _ owed: Int) -> EconomyValues.LoanYear {
        EconomyValues.LoanYear(monthlyPayment: payment, owed: owed)
    }

    func testCurrentYearUsesBaseValuesAsIs() throws {
        let years = try FutureSimulation.project(
            monthlyIncome: 40_000, monthlyExpensesExcludingLoans: 25_000,
            loanSchedule: [0: loanYear(6_000, 1_200_000), 1: loanYear(0, 0)],
            assumptions: SimulationAssumptions(salaryGrowth: 3, inflation: 2, horizonYears: 5))
        XCTAssertEqual(years.count, 6) // current year + 5 future years
        XCTAssertEqual(years[0].income, 40_000)
        XCTAssertEqual(years[0].expenses, 25_000)
        XCTAssertEqual(years[0].loanPayment, 6_000)
        XCTAssertEqual(years[0].surplus, 9_000)
        XCTAssertEqual(years[0].remainingDebt, 1_200_000)
    }

    func testIncomeAndExpensesCompound() throws {
        let years = try FutureSimulation.project(
            monthlyIncome: 10_000, monthlyExpensesExcludingLoans: 10_000,
            loanSchedule: [:],
            assumptions: SimulationAssumptions(salaryGrowth: 10, inflation: 5, horizonYears: 2))
        XCTAssertEqual(years[1].income, 11_000)
        XCTAssertEqual(years[1].expenses, 10_500)
        XCTAssertEqual(years[2].income, 12_100)
        XCTAssertEqual(years[2].expenses, 11_025)
    }

    func testLoanPaymentComesFromScheduleNotInflation() throws {
        // Payment stays exactly as scheduled while non-loan expenses inflate.
        let years = try FutureSimulation.project(
            monthlyIncome: 30_000, monthlyExpensesExcludingLoans: 20_000,
            loanSchedule: [0: loanYear(5_000, 900_000), 1: loanYear(5_000, 850_000)],
            assumptions: SimulationAssumptions(salaryGrowth: 0, inflation: 10, horizonYears: 1))
        XCTAssertEqual(years[1].loanPayment, 5_000)
        XCTAssertEqual(years[1].expenses, 22_000)
        XCTAssertEqual(years[1].surplus, 30_000 - 22_000 - 5_000)
    }

    func testMissingScheduleOffsetIsRejected() {
        XCTAssertThrowsError(try FutureSimulation.project(
            monthlyIncome: 30_000, monthlyExpensesExcludingLoans: 20_000,
            loanSchedule: [0: loanYear(5_000, 900_000)],
            assumptions: SimulationAssumptions(salaryGrowth: 0, inflation: 0, horizonYears: 2))) { error in
            XCTAssertEqual(error as? FutureSimulationError, .missingLoanSchedule([1, 2]))
        }
    }

    func testMissingYearsAfterZeroDebtArePaidOff() throws {
        let years = try FutureSimulation.project(
            monthlyIncome: 30_000, monthlyExpensesExcludingLoans: 20_000,
            loanSchedule: [0: loanYear(5_000, 100_000), 1: loanYear(0, 0)],
            assumptions: SimulationAssumptions(horizonYears: 2))
        XCTAssertEqual(years[2].loanPayment, 0)
        XCTAssertEqual(years[2].remainingDebt, 0)
    }

    func testExplicitPrestartLoanDebtAndZeroPaymentAreAccepted() throws {
        let years = try FutureSimulation.project(
            monthlyIncome: 30_000, monthlyExpensesExcludingLoans: 20_000,
            loanSchedule: [
                0: loanYear(0, 1_000_000),
                1: loanYear(0, 1_000_000),
                2: loanYear(5_000, 500_000)
            ],
            assumptions: SimulationAssumptions(horizonYears: 2))
        XCTAssertEqual(years[0].loanPayment, 0)
        XCTAssertEqual(years[0].remainingDebt, 1_000_000)
        XCTAssertEqual(years[1].remainingDebt, 1_000_000)
        XCTAssertEqual(years[2].loanPayment, 5_000)
        XCTAssertEqual(years[2].remainingDebt, 500_000)
    }

    func testCumulativeSurplusAccumulates() throws {
        let years = try FutureSimulation.project(
            monthlyIncome: 30_000, monthlyExpensesExcludingLoans: 20_000,
            loanSchedule: [:],
            assumptions: SimulationAssumptions(salaryGrowth: 0, inflation: 0, horizonYears: 3))
        XCTAssertEqual(years.map(\.cumulativeSurplus), [10_000, 20_000, 30_000, 40_000])
    }

    func testDebtFreeOffset() throws {
        let years = try FutureSimulation.project(
            monthlyIncome: 30_000, monthlyExpensesExcludingLoans: 20_000,
            loanSchedule: [0: loanYear(5_000, 100_000), 1: loanYear(5_000, 50_000), 2: loanYear(0, 0)],
            assumptions: SimulationAssumptions(horizonYears: 3))
        XCTAssertEqual(FutureSimulation.debtFreeOffset(in: years), 2)
    }

    func testDebtFreeOffsetNilWhenDebtFreeFromStart() throws {
        let years = try FutureSimulation.project(
            monthlyIncome: 30_000, monthlyExpensesExcludingLoans: 20_000,
            loanSchedule: [:],
            assumptions: SimulationAssumptions(horizonYears: 3))
        XCTAssertNil(FutureSimulation.debtFreeOffset(in: years))
    }

    func testDebtFreeOffsetNilWhenDebtRemains() throws {
        let years = try FutureSimulation.project(
            monthlyIncome: 30_000, monthlyExpensesExcludingLoans: 20_000,
            loanSchedule: [0: loanYear(5_000, 100_000), 1: loanYear(5_000, 90_000)],
            assumptions: SimulationAssumptions(horizonYears: 1))
        XCTAssertNil(FutureSimulation.debtFreeOffset(in: years))
    }

    func testAssumptionsClamped() throws {
        let years = try FutureSimulation.project(
            monthlyIncome: 10_000, monthlyExpensesExcludingLoans: 5_000,
            loanSchedule: [:],
            assumptions: SimulationAssumptions(salaryGrowth: 99, inflation: -99, horizonYears: 99))
        XCTAssertEqual(years.count, 31) // horizon clamped to 30
        XCTAssertEqual(years[1].income, 11_000) // growth clamped to 10%
        XCTAssertEqual(years[1].expenses, 4_900) // inflation clamped to -2%
    }

    func testSavingsGrowWithInflationAndAccumulate() throws {
        let years = try FutureSimulation.project(
            monthlyIncome: 40_000, monthlyExpensesExcludingLoans: 25_000,
            loanSchedule: [:],
            assumptions: SimulationAssumptions(salaryGrowth: 0, inflation: 10, horizonYears: 2),
            monthlySavings: 1_000)
        XCTAssertEqual(years[0].savings, 1_000)
        XCTAssertEqual(years[1].savings, 1_100)
        XCTAssertEqual(years[2].savings, 1_210)
        // Annual amounts (12 months) accumulate in nominal kronor.
        XCTAssertEqual(years[0].cumulativeSavings, 12_000)
        XCTAssertEqual(years[2].cumulativeSavings, 12_000 + 13_200 + 14_520)
    }

    func testSavingsDoNotReduceSurplus() throws {
        // Saving is a transfer, not spending: the surplus is the same
        // with and without a savings input.
        let withSavings = try FutureSimulation.project(
            monthlyIncome: 40_000, monthlyExpensesExcludingLoans: 25_000,
            loanSchedule: [:],
            assumptions: SimulationAssumptions(horizonYears: 1),
            monthlySavings: 5_000)
        let without = try FutureSimulation.project(
            monthlyIncome: 40_000, monthlyExpensesExcludingLoans: 25_000,
            loanSchedule: [:],
            assumptions: SimulationAssumptions(horizonYears: 1))
        XCTAssertEqual(withSavings.map(\.surplus), without.map(\.surplus))
        XCTAssertEqual(without[0].savings, 0)
        XCTAssertEqual(without[0].cumulativeSavings, 0)
    }

    func testNegativeInputsAreRejected() {
        XCTAssertThrowsError(try FutureSimulation.project(
            monthlyIncome: -1_000, monthlyExpensesExcludingLoans: 0,
            loanSchedule: [:],
            assumptions: SimulationAssumptions(horizonYears: 1))) { error in
            XCTAssertEqual(error as? FutureSimulationError, .negativeIncome(-1_000))
        }
        XCTAssertThrowsError(try FutureSimulation.project(
            monthlyIncome: 0, monthlyExpensesExcludingLoans: -500,
            loanSchedule: [:],
            assumptions: SimulationAssumptions(horizonYears: 1))) { error in
            XCTAssertEqual(error as? FutureSimulationError, .negativeExpenses(-500))
        }
        XCTAssertThrowsError(try FutureSimulation.project(
            monthlyIncome: 0, monthlyExpensesExcludingLoans: 0,
            loanSchedule: [:],
            assumptions: SimulationAssumptions(horizonYears: 1), monthlySavings: -1)) { error in
            XCTAssertEqual(error as? FutureSimulationError, .negativeSavings(-1))
        }
    }

    func testInvalidLoanScheduleIsRejected() {
        XCTAssertThrowsError(try FutureSimulation.project(
            monthlyIncome: 30_000, monthlyExpensesExcludingLoans: 20_000,
            loanSchedule: [0: loanYear(-1, 100_000)],
            assumptions: SimulationAssumptions(horizonYears: 1))) { error in
            XCTAssertEqual(error as? FutureSimulationError, .invalidLoanSchedule([0]))
        }
    }
}
