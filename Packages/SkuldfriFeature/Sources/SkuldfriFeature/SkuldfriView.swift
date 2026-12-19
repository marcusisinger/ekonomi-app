#if canImport(SwiftUI)
import SwiftUI
import TipKit
import EconomyKit

/// Skuldfri module entry point — ported from loan-app's loanApp.swift.
/// Shows the onboarding sheet once, configures tips, loads/saves loans.
public struct SkuldfriView: View {
    @AppStorage("hasShownOnboarding") var hasShownOnboarding = false

    @StateObject private var loanData = LoanData()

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

        LoanList(loanData: loanData)
            .task {
                try? Tips.configure([
                    .displayFrequency(.hourly),
                    .datastoreLocation(.applicationDefault)
                ])
                loanData.load()
            }
            .sheet(isPresented: displayFirstSheetBinding) {
                OnboardingView(model: OnboardingViewModel(type: .start), dismissal: displayFirstSheetBinding)
                    .onDisappear {
                        hasShownOnboarding = true
                    }
            }
            .onChange(of: loanData.loans) {
                loanData.save()
            }
    }
}
#endif