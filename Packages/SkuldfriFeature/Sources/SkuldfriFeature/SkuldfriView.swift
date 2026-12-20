#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

/// Skuldfri module entry point — ported from loan-app's loanApp.swift.
/// Shows the onboarding sheet once, configures tips, loads/saves loans.
public struct SkuldfriView: View {
    @AppStorage("hasShownOnboarding") var hasShownOnboarding = false

    @StateObject private var loanData = LoanData()
    @StateObject private var economy = EconomyStoreModel()
    @State private var isAddingNewLoan = false
    @State private var newLoan = Loan()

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
                HStack(spacing: 8) {
                    Text(EconomyLocale.isSwedish ? "Lån" : "Loans")
                        .font(.title2.weight(.bold))
                        .lineLimit(1)
                    Spacer()
                    Button {
                        newLoan = Loan(size: nil, interest: 3, years: 1)
                        isAddingNewLoan = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.title3)
                            .padding(6)
                            .background(Color(.secondarySystemBackground), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(EconomyLocale.isSwedish ? "Lägg till lån" : "Add loan")
                    SettingsButton()
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
                .background(.bar)
            }
            .sheet(isPresented: $isAddingNewLoan) {
                NavigationStack {
                    LoanEditor(loan: $newLoan)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button(EconomyLocale.isSwedish ? "Avbryt" : "Cancel") {
                                    isAddingNewLoan = false
                                }
                            }
                            ToolbarItem {
                                Button {
                                    loanData.add(newLoan)
                                    isAddingNewLoan = false
                                } label: {
                                    Text(EconomyLocale.isSwedish ? "Lägg till" : "Add")
                                }
                                .disabled(newLoan.title.isEmpty)
                            }
                        }
                }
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