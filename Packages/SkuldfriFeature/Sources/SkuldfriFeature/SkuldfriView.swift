#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

/// Skuldfri module entry point — ported from loan-app's loanApp.swift.
/// Shows the onboarding sheet once, configures tips, loads/saves loans.
public struct SkuldfriView: View {
    @AppStorage("hasShownOnboarding") var hasShownOnboarding = false

    @StateObject private var loanData = LoanData()
    @StateObject private var economy = EconomyStoreModel()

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
            .safeAreaInset(edge: .top) {
                HStack {
                    HouseholdBar()
                    Spacer()
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
                .background(.bar)
            }
            .task {
                loanData.load()
                publishLoanTotals()
            }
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

    /// Publishes the current monthly payment and remaining debt to the shared store.
    private func publishLoanTotals() {
        let cost = loanData.getCost()
        let payment = cost.getMonthlyTotal(0)
        // In demo mode (-EkSeed) keep the seeded payment when no loans exist yet.
        if payment <= 0, EconomyStore.shared.demoSeeded { return }
        let payments = loanData.loans.compactMap { loan -> EconomyValues.LoanPayment? in
            let monthly = loan.monthlyAtYear(year: loan.start)
            guard monthly > 0 else { return nil }
            return EconomyValues.LoanPayment(id: loan.id, title: loan.title.isEmpty ? "Lån" : loan.title, monthly: monthly)
        }
        EconomyStore.shared.update {
            $0.loanPaymentMonthly = payment > 0 ? payment : nil
            $0.loanPayments = payments
            $0.remainingDebt = cost.remainingDebt()
        }
    }
}
#endif