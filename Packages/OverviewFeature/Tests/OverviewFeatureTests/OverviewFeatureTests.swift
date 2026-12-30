#if canImport(SwiftUI)
import XCTest
import EconomyKit
@testable import OverviewFeature

final class OverviewFeatureTests: XCTestCase {
    func testSimulationErrorTextIsBilingual() {
        let cases: [(FutureSimulationError, String, String)] = [
            (.negativeIncome(100),
             "Negativ inkomst kan inte prognostiseras. Kontrollera Budget.",
             "Income cannot be negative. Check Budget."),
            (.negativeExpenses(50),
             "Utgifterna exklusive lån måste vara positiva. Kontrollera Budget.",
             "Expenses excluding loans must be positive. Check Budget."),
            (.negativeSavings(25),
             "Sparandet kan inte vara negativt.",
             "Savings cannot be negative."),
            (.incompleteBudget,
             "Budget saknar inkomst eller utgifter. Lägg till budgetdata först.",
             "Budget income or expenses are missing. Add budget data first."),
            (.invalidLoanSchedule([1]),
             "Låneschemat innehåller negativa betalningar eller skulder. Kontrollera Lån-fliken.",
             "The loan schedule contains negative payments or debt. Check the Loans tab."),
            (.unexpected("boom"),
             "Prognosen kunde inte beräknas. Kontrollera Budget och Lån.",
             "The forecast could not be calculated. Check Budget and Loans."),
        ]
        for (error, swedish, english) in cases {
            XCTAssertEqual(simulationErrorText(error, swedish: true), swedish)
            XCTAssertEqual(simulationErrorText(error, swedish: false), english)
        }
    }

    func testSimulationErrorTextMissingLoanScheduleListsOffsets() {
        XCTAssertEqual(
            simulationErrorText(.missingLoanSchedule([1, 3]), swedish: true),
            "Låneschemat saknar år: 1, 3. Kontrollera Lån-fliken.")
        XCTAssertEqual(
            simulationErrorText(.missingLoanSchedule([2]), swedish: false),
            "The loan schedule is missing years: 2. Check the Loans tab.")
    }
}
#endif
