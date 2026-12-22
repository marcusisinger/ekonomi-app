#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

/// Skuldfri module entry point — ported from loan-app's loanApp.swift.
/// Shows the onboarding sheet once, configures tips, loads/saves loans.
public struct SkuldfriView: View {
    @AppStorage("hasShownOnboarding") var hasShownOnboarding = false

    @StateObject private var loanData = LoanData()
    @StateObject private var economy = EconomyStoreModel()
    @ObservedObject private var householdStore = HouseholdStore.shared

    public init() {}

    public var body: some View {
        let displayFirstSheetBinding = Binding<Bool>(
            get: {
                if hasShownOnboarding {
                    return false
                } else {
                    return true
                }
            },
            set: { newValue in
                if newValue {
                    hasShownOnboarding = false
                } else {
                    hasShownOnboarding = true
                }
            }
        )

        LoanList(loanData: loanData, economy: economy)
            .task { loadLoans() }
            // Loans are stored per household; switching households reloads
            // the new household's loans and republishes their totals.
            .onChange(of: householdStore.selectedHouseholdID) { loadLoans() }
            .sheet(isPresented: displayFirstSheetBinding) {
                OnboardingView(model: OnboardingViewModel(type: .start), dismissal: displayFirstSheetBinding)
                    .onDisappear {
                        hasShownOnboarding = true
                    }
            }
            .onChange(of: loanData.loans) {
                loanData.save()
                publishLoanTotals()
            }
    }

    private func loadLoans() {
        loanData.load(householdID: householdStore.selectedHouseholdID)
        publishLoanTotals()
    }

    /// Publishes the current monthly payment and remaining debt to the shared store.
    private func publishLoanTotals() {
        let cost = loanData.getCost()
        let payment = cost.getMonthlyTotal(0)
        // In demo mode (-EkSeed) keep the seeded payment when no loans exist yet.
        if payment <= 0, EconomyStore.shared.demoSeeded { return }
        let payments = loanData.loans.compactMap { loan -> EconomyValues.LoanPayment? in
            let monthly = loan.monthlyAtYear(year: loan.start)
            guard monthly > 0 else { return nil }
            // First-year interest/principal split from the payback schedule,
            // scaled so the parts sum to the (net of tax deduction) payment.
            let firstBill = loan.paybackSchedule.first(where: { $0.year == loan.start })
            var interest = firstBill?.monthlyInterest ?? 0
            var mortgage = firstBill?.monthlyMortgage ?? 0
            let gross = interest + mortgage
            if gross > 0 {
                interest *= monthly / gross
                mortgage *= monthly / gross
            }
            return EconomyValues.LoanPayment(id: loan.id, title: loan.title.isEmpty ? "Lån" : loan.title, monthly: monthly, monthlyInterest: interest, monthlyMortgage: mortgage)
        }
        EconomyStore.shared.update {
            $0.loanPaymentMonthly = payment > 0 ? payment : nil
            $0.loanPayments = payments
            $0.remainingDebt = cost.remainingDebt()
        }
    }
}
#endif