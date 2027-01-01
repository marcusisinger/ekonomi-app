#if canImport(SwiftUI)
import SwiftUI
import EconomyKit
import SkuldfriCore

/// Skuldfri module entry point — ported from loan-app's loanApp.swift.
/// Loads/saves loans and publishes totals; first-launch guidance is the
/// guided tour in the Hem tab (GuidedTour).
public struct SkuldfriView: View {
    @StateObject private var loanData = LoanData()
    @StateObject private var economy = EconomyStoreModel()
    @ObservedObject private var householdStore = HouseholdStore.shared
    private let addFirstLoanRequest: Binding<Bool>?

    public init(addFirstLoanRequest: Binding<Bool>? = nil) {
        self.addFirstLoanRequest = addFirstLoanRequest
    }

    public var body: some View {
        LoanList(loanData: loanData, economy: economy, addFirstLoanRequest: addFirstLoanRequest)
            .task { loadLoans() }
            // Loans are stored per household; switching households reloads
            // the new household's loans and republishes their totals.
            .onChange(of: householdStore.selectedHouseholdID) { loadLoans() }
            .onChange(of: loanData.loans) {
                loanData.save()
                publishCurrentLoanTotals()
            }
    }

    private func loadLoans() {
        loanData.load(householdID: householdStore.selectedHouseholdID)
        #if DEBUG
        if EconomyStore.shared.demoSeeded, loanData.loans.isEmpty {
            loanData.loans = Loan.demoLoans
            loanData.save()
        }
        #endif
        publishCurrentLoanTotals()
    }

    /// Publishes the current monthly payment and remaining debt to the shared store.
    private func publishCurrentLoanTotals() {
        publishLoanTotals(loans: loanData.loans)
    }
}

/// Loads the household's loans from disk and publishes their totals
/// (payment, remaining debt, schedule, interest rebate) to the shared
/// store. Called by the Lån tab on load/change and by the app at
/// launch, so Hem shows loan data without the Lån tab being visited
/// first.
public func publishLoanTotals(householdID: UUID?) {
    let loanData = LoanData()
    loanData.load(householdID: householdID)
    publishLoanTotals(loans: loanData.loans)
}

private func publishLoanTotals(loans: [Loan]) {
    let cost = Cost(bills: loans.flatMap(\.paybackSchedule), schedules: loans.map(\.paybackSchedule))
    let payment = cost.getMonthlyTotal(0)
    let payments = loans.compactMap { Loan.loanPayment(for: $0) }
    // Interest tax deduction (ränteavdrag): 30% of the interest
    // paid each year on deductible loans only, so a second Cost is
    // built from those loans alone.
    let deductibleCost = Cost(bills: loans
        .filter(\.deductible)
        .flatMap(\.paybackSchedule))
    EconomyStore.shared.update {
        $0.loanPaymentMonthly = payment > 0 ? payment : nil
        $0.loanPayments = payments
        $0.loanAmortizationProfiles = loans.compactMap(\.amortizationProfile)
        $0.remainingDebt = cost.remainingDebt()
        $0.loanSchedule = Dictionary(uniqueKeysWithValues: Loan.simulationSchedule(for: loans).map {
            ($0.year, EconomyValues.LoanYear(
                monthlyPayment: $0.monthlyInterest + $0.monthlyMortgage,
                owed: Int($0.owed.rounded())))
        })
        $0.interestRebateByYear = Dictionary(uniqueKeysWithValues: deductibleCost.totalBills().map {
            ($0.year, Int(($0.monthlyInterest * 12 * 0.3).rounded()))
        })
    }
}
#endif